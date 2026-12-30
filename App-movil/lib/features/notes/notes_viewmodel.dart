// ViewModel de Notas: lista, búsqueda y cambios.

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/models/note.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/notes_repository.dart';
import '../auth/auth_viewmodel.dart';

/// Carga las notas guardadas en el PC, las filtra por búsqueda y vuelve a pedirlas tras cada cambio.
class NotesViewModel extends ChangeNotifier {
  NotesViewModel(this._repository, this._auth) {
    load();
  }

  final NotesRepository _repository;
  final AuthViewModel _auth;

  List<Note>? _notes;
  String _query = '';
  String? _error;
  String? _message;
  int _requests = 0;
  Timer? _searchTimer;
  Timer? _messageTimer;
  bool _disposed = false;

  /// `null` hasta que se reciben.
  List<Note>? get notes => _notes;
  String get query => _query;
  String? get error => _error;
  String? get message => _message;

  /// Vuelve a pedir las notas de la búsqueda actual.
  Future<void> load() async {
    final request = ++_requests;
    try {
      final notes = await _repository.list(query: _query);
      // Mientras llegaba se ha pedido otra lista: esta se descarta.
      if (request != _requests) return;
      _notes = notes;
      _error = null;
    } catch (error) {
      if (_auth.handleSessionError(error) || request != _requests) return;
      _error = agentErrorText(error);
    }
    if (!_disposed) notifyListeners();
  }

  /// Filtra por [query], esperando 300 ms a que se deje de escribir.
  void search(String query) {
    _query = query.trim();
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 300), load);
  }

  /// Crea una nota (sin [id]) o edita la nota [id]. Lanza el error si el agente no la guarda.
  Future<void> save({int? id, required String content}) =>
      _change(() => id == null ? _repository.create(content) : _repository.update(id, content));

  /// Borra la nota [id]. Lanza el error si no se puede.
  Future<void> delete(int id) => _change(() => _repository.delete(id));

  Future<void> _change(Future<void> Function() change) async {
    try {
      await change();
    } catch (error) {
      _auth.handleSessionError(error);
      rethrow;
    }
    await load();
  }

  /// Muestra [text] como aviso durante 2,2 s.
  void showMessage(String text) {
    if (_disposed) return;
    _messageTimer?.cancel();
    _message = text;
    _messageTimer = Timer(const Duration(milliseconds: 2200), () {
      _message = null;
      notifyListeners();
    });
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _searchTimer?.cancel();
    _messageTimer?.cancel();
    super.dispose();
  }
}
