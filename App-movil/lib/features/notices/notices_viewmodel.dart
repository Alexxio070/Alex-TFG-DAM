// ViewModel del historial de avisos: lista, filtros, búsqueda y cambios.

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/models/notice.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/notice_repository.dart';
import '../auth/auth_viewmodel.dart';
import '../settings/settings_viewmodel.dart';

/// Carga los avisos guardados en el PC que cumplen los filtros, y los vuelve a pedir cuando llega
/// uno nuevo.
class NoticesViewModel extends ChangeNotifier {
  NoticesViewModel(this._repository, this._auth, this._settings) {
    _lastNoticeId = _settings.lastNoticeId;
    _settings.addListener(_onSettingsChanged);
    load();
  }

  final NoticeRepository _repository;
  final AuthViewModel _auth;
  final SettingsViewModel _settings;

  List<Notice>? _notices;
  NoticeOrigin? _origin;
  bool _unreadOnly = false;
  String _query = '';
  String? _error;
  int? _lastNoticeId;
  int _requests = 0;
  Timer? _searchTimer;
  bool _disposed = false;

  /// `null` hasta que se reciben.
  List<Notice>? get notices => _notices;

  /// `null` si se muestran los de cualquier origen.
  NoticeOrigin? get origin => _origin;
  bool get unreadOnly => _unreadOnly;
  bool get filtered => _origin != null || _unreadOnly || _query.isNotEmpty;
  String? get error => _error;

  Future<void> load() => _try(() async {});

  Future<void> setOrigin(NoticeOrigin? origin) {
    _origin = origin;
    notifyListeners();
    return load();
  }

  Future<void> setUnreadOnly(bool value) {
    _unreadOnly = value;
    notifyListeners();
    return load();
  }

  /// Filtra por [query], esperando 300 ms a que se deje de escribir.
  void search(String query) {
    _query = query.trim();
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 300), load);
  }

  Future<void> setRead(Notice notice, {required bool read}) =>
      _try(() => _repository.setRead(notice.id, read: read));

  Future<void> delete(Notice notice) => _try(() => _repository.delete(notice.id));

  /// Borra todo el historial, también lo que ocultan los filtros.
  Future<void> clear() => _try(_repository.clear);

  void _onSettingsChanged() {
    if (_settings.lastNoticeId == _lastNoticeId) return;
    _lastNoticeId = _settings.lastNoticeId;
    load();
  }

  // Hace el cambio y vuelve a pedir la lista; si mientras llega se pide otra, esta se descarta.
  Future<void> _try(Future<void> Function() change) async {
    try {
      await change();
      final request = ++_requests;
      final notices = await _repository.list(
        origin: _origin,
        unreadOnly: _unreadOnly,
        query: _query,
      );
      if (request != _requests) return;
      _notices = notices;
      _error = null;
    } catch (error) {
      if (_auth.handleSessionError(error)) return;
      _error = agentErrorText(error);
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _settings.removeListener(_onSettingsChanged);
    _searchTimer?.cancel();
    super.dispose();
  }
}
