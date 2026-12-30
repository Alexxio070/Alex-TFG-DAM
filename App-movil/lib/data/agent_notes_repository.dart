// Notas del agente, según doc/agente/notas.md.

import 'agent_api.dart';
import 'models/note.dart';
import 'repositories/notes_repository.dart';

const _origins = {'movil': NoteOrigin.mobile, 'pc': NoteOrigin.pc};

/// Usa las rutas de `/notas` por la conexión elegida en Ajustes.
class AgentNotesRepository implements NotesRepository {
  AgentNotesRepository(this._api);

  final AgentApi Function() _api;

  @override
  Future<List<Note>> list({String query = ''}) async {
    final body = await _api().request('GET', '/notas', query: {if (query.isNotEmpty) 'q': query});
    return parseReply(() => [for (final note in (body as Map)['notas'] as List) _note(note)]);
  }

  @override
  Future<void> create(String content) =>
      _api().request('POST', '/notas', body: {'contenido': content});

  @override
  Future<void> update(int id, String content) =>
      _api().request('PUT', '/notas/$id', body: {'contenido': content});

  @override
  Future<void> delete(int id) => _api().request('DELETE', '/notas/$id');

  Note _note(Map<Object?, Object?> json) => Note(
    id: json['id'] as int,
    content: json['contenido'] as String,
    origin: _origins[json['origen']]!,
    createdAt: DateTime.parse(json['creado_en'] as String).toLocal(),
    updatedAt: DateTime.parse(json['actualizado_en'] as String).toLocal(),
  );
}
