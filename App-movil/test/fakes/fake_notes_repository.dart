// Notas en memoria para los tests, empezando con 3 de ejemplo.

import 'package:sysmote/data/models/note.dart';
import 'package:sysmote/data/repositories/notes_repository.dart';

class FakeNotesRepository implements NotesRepository {
  FakeNotesRepository() {
    final now = DateTime.now();
    _notes = [
      Note(
        id: 1,
        content: 'https://docs.flutter.dev/cookbook',
        origin: NoteOrigin.mobile,
        createdAt: now.subtract(const Duration(minutes: 5)),
        updatedAt: now.subtract(const Duration(minutes: 5)),
      ),
      Note(
        id: 2,
        content: 'sudo systemctl restart nginx && journalctl -u nginx -f',
        origin: NoteOrigin.pc,
        createdAt: now.subtract(const Duration(days: 1)),
        updatedAt: now.subtract(const Duration(days: 1)),
      ),
      Note(
        id: 3,
        content:
            'Llamar al técnico para el router. Su web: www.tecnico-local.es, '
            'abre de lunes a viernes.',
        origin: NoteOrigin.mobile,
        createdAt: now.subtract(const Duration(days: 3)),
        updatedAt: now.subtract(const Duration(days: 3)),
      ),
    ];
  }

  late List<Note> _notes;
  int _nextId = 4;

  /// Si no es `null`, todas las peticiones fallan con ese error.
  Object? error;

  void _check() {
    if (error case final error?) throw error;
  }

  @override
  Future<List<Note>> list({String query = ''}) async {
    _check();
    final text = query.trim().toLowerCase();
    final result =
        _notes.where((n) => text.isEmpty || n.content.toLowerCase().contains(text)).toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return result;
  }

  @override
  Future<void> create(String content) async {
    _check();
    final now = DateTime.now();
    _notes.add(
      Note(
        id: _nextId++,
        content: content,
        origin: NoteOrigin.mobile,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  @override
  Future<void> update(int id, String content) async {
    _check();
    _notes = [
      for (final n in _notes)
        if (n.id == id)
          Note(
            id: n.id,
            content: content,
            origin: n.origin,
            createdAt: n.createdAt,
            updatedAt: DateTime.now(),
          )
        else
          n,
    ];
  }

  @override
  Future<void> delete(int id) async {
    _check();
    _notes = _notes.where((n) => n.id != id).toList();
  }
}
