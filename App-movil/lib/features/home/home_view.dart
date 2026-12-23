// Pantalla de Inicio: cuadrícula de macros, botón de añadir y aviso de ejecución.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_fab.dart';
import '../../core/widgets/app_toast.dart';
import '../../data/models/home_item.dart';
import 'home_viewmodel.dart';
import 'macro_detail_view.dart';
import 'run_macro.dart';
import 'widgets/folder_dialog.dart';
import 'widgets/folder_edit_sheet.dart';
import 'widgets/folder_trash_dialog.dart';
import 'widgets/macro_grid.dart';
import 'widgets/new_macro_dialog.dart';

/// Conecta la cuadrícula con [HomeViewModel] y abre los diálogos de Inicio.
class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<HomeViewModel>().load();
    });
  }

  void _handleDelete(BuildContext context, HomeViewModel vm, String id) {
    final item = vm.items.where((i) => i.id == id).firstOrNull;
    if (item is Folder && item.children.isNotEmpty) {
      showFolderTrashDialog(
        context,
        folder: item,
        onUngroup: () => vm.ungroupFolder(id),
        onDelete: () => vm.deleteItem(id),
      );
    } else {
      vm.deleteItem(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HomeViewModel>();
    final toast = vm.toast;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    if (!vm.loaded) {
      return switch (vm.loadError) {
        null => const Center(child: CircularProgressIndicator()),
        final error => _LoadError(error, onRetry: vm.load),
      };
    }
    return Stack(
      children: [
        Positioned.fill(
          child: MacroGrid(
            items: vm.items,
            onTap: (item) => switch (item) {
              Macro() => runMacro(context, item),
              Folder() => showFolderDialog(context, item),
            },
            onEdit: (item) => switch (item) {
              Macro() => showMacroDetail(context, item),
              Folder() => showFolderEditSheet(context, item),
            },
            onMove: vm.moveItem,
            onMerge: vm.mergeInto,
            onDelete: (id) => _handleDelete(context, vm, id),
            onDraggingChanged: vm.setDragging,
          ),
        ),
        if (vm.items.isEmpty) const _EmptyGrid(),
        if (!vm.dragging)
          Positioned(
            right: 20,
            bottom: 28 + bottomInset,
            child: AppFab(
              label: 'Añadir macro',
              onTap: () => vm.isFull ? vm.showFullToast() : showNewMacroDialog(context),
            ),
          ),
        if (toast != null && !vm.dragging)
          Positioned(
            left: 20,
            right: 96,
            bottom: 28 + bottomInset,
            child: AppToast(text: toast.title, subtitle: toast.command),
          ),
      ],
    );
  }
}

class _EmptyGrid extends StatelessWidget {
  const _EmptyGrid();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Text(
          'Pulsa «+» para guardar un comando y ejecutarlo en tu PC con un toque',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, height: 1.45, color: context.tokens.muted2),
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError(this.message, {required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, height: 1.45, color: t.ink),
            ),
            AppButton(label: 'Reintentar', fill: t.accent, onPressed: onRetry),
          ],
        ),
      ),
    );
  }
}
