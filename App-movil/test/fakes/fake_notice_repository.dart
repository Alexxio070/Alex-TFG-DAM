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

  @override
  Stream<NoticeBatch> watch({int? since}) {
    this.since.add(since);
    if (error case final error?) return Stream.error(error);
    final connection = StreamController<NoticeBatch>();
    connections.add(connection);
    return connection.stream;
  }
}
