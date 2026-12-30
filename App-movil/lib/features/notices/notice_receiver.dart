// Recepción de los avisos del PC, con la app abierta o en segundo plano.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../data/models/notice.dart';
import '../../data/repositories/notice_repository.dart';
import '../../data/repositories/notice_service.dart';
import '../auth/auth_viewmodel.dart';
import '../settings/settings_viewmodel.dart';

const _firstRetry = Duration(seconds: 5);
const _maxRetry = Duration(minutes: 5);

// Con más avisos pendientes que estos se muestra solo un resumen.
const _maxSeparateNotices = 5;

/// Mantiene el servicio de Android y la conexión de avisos mientras «Recibir avisos» esté activado
/// y haya una sesión, y muestra cada aviso como notificación. Si se corta, reintenta cada vez más
/// espaciado. No depende de que haya pantalla: Android puede recrear solo el servicio.
class NoticeReceiver {
  NoticeReceiver(this._settings, this._readAuth, this._repository, this._service) {
    _settings.addListener(_sync);
    _lifecycle = AppLifecycleListener(onResume: _onResume);
    _sync();
  }

  final SettingsViewModel _settings;
  final AuthViewModel Function() _readAuth;
  final NoticeRepository _repository;
  final NoticeService _service;

  late final AppLifecycleListener _lifecycle;
  AuthViewModel? _auth;
  bool? _active;
  bool _loggedIn = false;
  bool _enabling = false;
  Object? _run;
  StreamIterator<NoticeBatch>? _batches;
  Completer<void>? _waiting;

  /// Mientras se piden los permisos al activar los avisos.
  bool get enabling => _enabling;

  /// Pide los permisos y activa la recepción. Devuelve `false` si no se permiten notificaciones.
  Future<bool> enable() async {
    _enabling = true;
    try {
      if (!await _service.requestPermission()) return false;
      await _settings.setReceiveNotices(true);
      await _service.requestBatteryExemption();
      return true;
    } finally {
      _enabling = false;
    }
  }

  Future<void> disable() => _settings.setReceiveNotices(false);

  void _sync() {
    if (!_settings.ready) return;
    // La sesión no se lee hasta tener los ajustes: al crearse ya usa la dirección del agente.
    final auth = _auth ??= _readAuth()..addListener(_sync);
    if (auth.stage == AuthStage.loading) return;
    final loggedIn = auth.stage == AuthStage.loggedIn;
    final justLoggedIn = loggedIn && !_loggedIn;
    _loggedIn = loggedIn;
    final active = _settings.receiveNotices && (loggedIn || auth.awaitingAgent);
    if (active == _active) {
      if (justLoggedIn) _retryNow();
      return;
    }
    _active = active;
    if (active) {
      _service.start();
      _keepReceiving(_run = Object());
    } else {
      _stopReceiving();
      _service.stop();
    }
  }

  // Al volver a la app se reintenta ya, y se arranca el servicio si Android no lo permitió antes.
  void _onResume() {
    if (_active != true) return;
    _service.start();
    _retryNow();
  }

  void _retryNow() {
    if (_waiting case final waiting? when !waiting.isCompleted) waiting.complete();
  }

  void _stopReceiving() {
    _run = null;
    _batches?.cancel().ignore();
    _retryNow();
  }

  Future<void> _keepReceiving(Object run) async {
    var delay = _firstRetry;
    while (identical(run, _run)) {
      final connected = await _receive(run);
      if (!identical(run, _run)) return;
      if (connected) {
        delay = _firstRetry;
        _service.setConnected(false);
      }
      await _wait(delay);
      delay = delay * 2 < _maxRetry ? delay * 2 : _maxRetry;
    }
  }

  Future<void> _wait(Duration delay) async {
    final waiting = _waiting = Completer<void>();
    final timer = Timer(delay, _retryNow);
    await waiting.future;
    timer.cancel();
  }

  // Recibe avisos hasta que se corta la conexión. Devuelve si llegó a conectar.
  Future<bool> _receive(Object run) async {
    final auth = _auth!;
    if (auth.stage != AuthStage.loggedIn) await auth.refresh();
    if (auth.stage != AuthStage.loggedIn || !identical(run, _run)) return false;
    var connected = false;
    final batches = _batches = StreamIterator(_repository.watch(since: _settings.lastNoticeId));
    try {
      while (await batches.moveNext() && identical(run, _run)) {
        if (!connected) _service.setConnected(true);
        connected = true;
        await _show(batches.current);
      }
    } on Exception catch (error) {
      // Cualquier otro fallo es de conexión: se reintenta.
      if (identical(run, _run)) auth.handleSessionError(error);
    } finally {
      batches.cancel().ignore();
    }
    return connected;
  }

  Future<void> _show(NoticeBatch batch) async {
    final notices = batch.notices;
    if (notices.length > _maxSeparateNotices) {
      await _service.show(
        id: notices.last.id,
        title: '${notices.length} avisos nuevos del PC',
        message: 'El último: ${notices.last.title}',
      );
    } else {
      for (final notice in notices) {
        await _service.show(id: notice.id, title: notice.title, message: notice.message);
      }
    }
    if (batch.lastId != _settings.lastNoticeId) await _settings.setLastNoticeId(batch.lastId);
  }

  void dispose() {
    _settings.removeListener(_sync);
    _auth?.removeListener(_sync);
    _lifecycle.dispose();
    _stopReceiving();
  }
}
