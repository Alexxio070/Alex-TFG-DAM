// Pantalla de Notas: buscador, lista y botón de nueva nota.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/open_link.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_fab.dart';
import '../../core/widgets/app_search_field.dart';
import '../../core/widgets/app_toast.dart';
import '../../data/models/note.dart';
import '../../data/repositories/notes_repository.dart';
import '../auth/auth_viewmodel.dart';
import 'note_form_view.dart';
import 'notes_viewmodel.dart';
import 'widgets/note_card.dart';

/// Lista de notas con búsqueda; tocar editar o «+» abre [NoteFormView]. Se pide cada vez que se
/// entra en la sección.
class NotesView extends StatelessWidget {
  const NotesView({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) =>
        NotesViewModel(context.read<NotesRepository>(), context.read<AuthViewModel>()),
    child: const _NotesBody(),
  );
}

class _NotesBody extends StatelessWidget {
  const _NotesBody();

  Future<void> _copy(NotesViewModel vm, Note note) async {
    await Clipboard.setData(ClipboardData(text: note.content));
    vm.showMessage('Copiado');
  }

  Future<void> _open(NotesViewModel vm, String url) async {
    if (!await openLink(url)) vm.showMessage('No se pudo abrir el enlace');
  }

  void _openForm(BuildContext context, NotesViewModel vm, [Note? note]) => Navigator.of(context)
      .push(
        MaterialPageRoute<void>(
          builder: (_) => NoteFormView(vm: vm, note: note),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<NotesViewModel>();
    final message = vm.message;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Stack(
      children: [
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: AppSearchField(hint: 'Buscar notas', onChanged: vm.search),
            ),
            if (vm.error case final error?)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    Text(error, style: const TextStyle(fontSize: 13, color: kRed)),
                    AppButton(label: 'Reintentar', onPressed: vm.load),
                  ],
                ),
              ),
            Expanded(
              child: _NotesList(vm: vm, onOpen: _open, onCopy: _copy, onEdit: _openForm),
            ),
          ],
        ),
        Positioned(
          right: 20,
          bottom: 28 + bottomInset,
          child: AppFab(label: 'Nueva nota', onTap: () => _openForm(context, vm)),
        ),
        if (message != null)
          Positioned(
            left: 20,
            right: 96,
            bottom: 28 + bottomInset,
            child: AppToast(text: message),
          ),
      ],
    );
  }
}

class _NotesList extends StatelessWidget {
  const _NotesList({
    required this.vm,
    required this.onOpen,
    required this.onCopy,
    required this.onEdit,
  });

  final NotesViewModel vm;
  final Future<void> Function(NotesViewModel vm, String url) onOpen;
  final Future<void> Function(NotesViewModel vm, Note note) onCopy;
  final void Function(BuildContext context, NotesViewModel vm, Note note) onEdit;

  @override
  Widget build(BuildContext context) {
    final notes = vm.notes;
    if (notes == null) {
      return vm.error == null
          ? const Center(child: CircularProgressIndicator())
          : const SizedBox.shrink();
    }
    if (notes.isEmpty) {
      return RefreshIndicator(
        onRefresh: vm.load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: vm.query.isEmpty
                  ? const _Placeholder(
                      title: 'Aún no hay notas',
                      body: 'Crea una nota para dejarla también en tu PC.',
                    )
                  : _Placeholder(title: 'Sin resultados para «${vm.query}»', body: ''),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: vm.load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(12, 8, 12, 100 + MediaQuery.paddingOf(context).bottom),
        itemCount: notes.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final note = notes[index];
          return NoteCard(
            key: ValueKey(note.id),
            note: note,
            onOpenLink: (url) => onOpen(vm, url),
            onCopy: () => onCopy(vm, note),
            onEdit: () => onEdit(context, vm, note),
          );
        },
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: t.ink),
            ),
            if (body.isNotEmpty)
              Text(
                body,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: t.muted),
              ),
          ],
        ),
      ),
    );
  }
}
