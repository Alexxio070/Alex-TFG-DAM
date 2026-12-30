// Avisos en memoria para los tests.

import 'dart:async';

import 'package:sysmote/data/models/notice.dart';
import 'package:sysmote/data/repositories/notice_repository.dart';

/// [NoticeRepository] que guarda cada conexión para mandar avisos por ella o cortarla.
class FakeNoticeRepository implements NoticeRepository {
  final connections = <StreamController<NoticeBatch>>[];
  final since = <int?>[];

  /// Si no es `null`, conectar falla con ese error.
  Object? error;

  /// Historial, con el más reciente primero, y error de sus peticiones.
  List<Notice> history = [];
  Object? historyError;

  @override
  Stream<NoticeBatch> watch({int? since}) {
    this.since.add(since);
    if (error case final error?) return Stream.error(error);
    final connection = StreamController<NoticeBatch>();
    connections.add(connection);
    return connection.stream;
  }

  void _check() {
    if (historyError case final error?) throw error;
  }

  @override
  Future<List<Notice>> list({
    NoticeOrigin? origin,
    bool unreadOnly = false,
    String query = '',
  }) async {
    _check();
    return [
      for (final notice in history)
        if ((origin == null || notice.origin == origin) &&
            (!unreadOnly || !notice.read) &&
            '${notice.title} ${notice.message}'.toLowerCase().contains(query.toLowerCase()))
          notice,
    ];
  }

  @override
  Future<void> setRead(int id, {required bool read}) async {
    _check();
    history = [
      for (final notice in history)
        notice.id == id ? testNotice(id, from: notice, read: read) : notice,
    ];
  }

  @override
  Future<void> delete(int id) async {
    _check();
    history = [
      for (final notice in history)
        if (notice.id != id) notice,
    ];
  }

  @override
  Future<void> clear() async {
    _check();
    history = [];
  }
}

/// Un aviso de ejemplo, o una copia de [from] con otro [read].
Notice testNotice(
  int id, {
  Notice? from,
  NoticeOrigin origin = NoticeOrigin.manual,
  String? title,
  String? message,
  bool read = false,
}) => Notice(
  id: id,
  origin: from?.origin ?? origin,
  title: from?.title ?? title ?? 'Aviso $id',
  message: from?.message ?? message ?? 'Mensaje $id',
  date: DateTime(2026, 12, 30, 12, id),
  read: read,
);
