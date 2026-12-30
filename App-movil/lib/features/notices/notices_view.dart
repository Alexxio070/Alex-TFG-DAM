// Pantalla de Avisos: historial de avisos del PC con filtros y búsqueda.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_search_field.dart';
import '../../core/widgets/app_segmented.dart';
import '../../core/widgets/app_top_bar.dart';
import '../../core/widgets/confirm_card.dart';
import '../../core/widgets/modal_card.dart';
import '../../data/models/notice.dart';
import '../../data/repositories/notice_repository.dart';
import '../auth/auth_viewmodel.dart';
import '../settings/settings_viewmodel.dart';
import 'notices_viewmodel.dart';

/// Historial de avisos. Se pide cada vez que se entra en la sección.
class NoticesView extends StatelessWidget {
  const NoticesView({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => NoticesViewModel(
      context.read<NoticeRepository>(),
      context.read<AuthViewModel>(),
      context.read<SettingsViewModel>(),
    ),
    child: const _NoticesBody(),
  );
}

class _NoticesBody extends StatelessWidget {
  const _NoticesBody();

  void _confirmClear(BuildContext context, NoticesViewModel vm) => showConfirmCard(
    context,
    title: '¿Vaciar los avisos?',
    body: 'Se borrarán del PC todos los avisos, también los que no se ven con los filtros.',
    confirmLabel: 'Vaciar',
    semanticsLabel: 'Vaciar avisos',
    onConfirm: vm.clear,
  );

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<NoticesViewModel>();
    final empty = vm.notices?.isEmpty ?? true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Row(
            spacing: 4,
            children: [
              Expanded(
                child: AppSearchField(hint: 'Buscar avisos', onChanged: vm.search),
              ),
              if (!empty)
                TopBarButton(
                  icon: AppIcon.trash,
                  label: 'Vaciar avisos',
                  onTap: () => _confirmClear(context, vm),
                ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          child: Row(
            spacing: 8,
            children: [
              AppSegmented<NoticeOrigin?>(
                label: 'Origen',
                value: vm.origin,
                onChanged: vm.setOrigin,
                options: [
                  (null, 'Todos'),
                  for (final origin in NoticeOrigin.values) (origin, origin.label),
                ],
              ),
              AppSegmented<bool>(
                label: 'Estado',
                value: vm.unreadOnly,
                onChanged: (_) => vm.setUnreadOnly(!vm.unreadOnly),
                options: const [(true, 'Sin leer')],
              ),
            ],
          ),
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
        Expanded(child: _NoticesList(vm: vm)),
      ],
    );
  }
}

class _NoticesList extends StatelessWidget {
  const _NoticesList({required this.vm});

  final NoticesViewModel vm;

  // Al abrir un aviso se da por leído.
  void _open(BuildContext context, Notice notice) {
    if (!notice.read) vm.setRead(notice, read: true);
    showBottomCard(
      context,
      builder: (_) => _NoticeDetail(vm: vm, notice: notice),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notices = vm.notices;
    if (notices == null) {
      return vm.error == null
          ? const Center(child: CircularProgressIndicator())
          : const SizedBox.shrink();
    }
    if (notices.isEmpty) {
      return Center(
        child: Text(
          vm.filtered ? 'Ningún aviso cumple los filtros' : 'Aún no hay avisos',
          style: TextStyle(fontSize: 15, color: context.tokens.muted2),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: vm.load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(12, 8, 12, 12 + MediaQuery.paddingOf(context).bottom),
        itemCount: notices.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) =>
            _NoticeCard(notice: notices[index], onTap: () => _open(context, notices[index])),
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.notice, required this.onTap});

  final Notice notice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: t.border),
    );
    return Material(
      color: t.surface,
      shape: shape,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Text(
                      notice.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: notice.read ? FontWeight.w500 : FontWeight.w700,
                        color: t.ink,
                      ),
                    ),
                  ),
                  if (!notice.read)
                    Semantics(
                      label: 'Sin leer',
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: t.accent),
                      ),
                    ),
                ],
              ),
              Text(
                notice.message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, height: 1.4, color: t.muted2),
              ),
              Text(
                '${notice.origin.label} · ${formatRelativeDate(notice.date, DateTime.now())}',
                style: TextStyle(fontSize: 12, color: t.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoticeDetail extends StatelessWidget {
  const _NoticeDetail({required this.vm, required this.notice});

  final NoticesViewModel vm;
  final Notice notice;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
      child: BottomSheetCard(
        bottomPadding: 20,
        children: [
          Text(
            notice.title,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: t.ink),
          ),
          Flexible(
            child: SingleChildScrollView(
              child: SelectableText(
                notice.message,
                style: TextStyle(fontSize: 15, height: 1.45, color: t.ink),
              ),
            ),
          ),
          Text(
            '${notice.origin.label} · ${formatDateTime(notice.date)}',
            style: TextStyle(fontSize: 12, color: t.muted),
          ),
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: AppButton(
                  label: 'Borrar',
                  textColor: kRed,
                  onPressed: () {
                    Navigator.of(context).pop();
                    vm.delete(notice);
                  },
                ),
              ),
              Expanded(
                child: AppButton(
                  label: 'Dejar sin leer',
                  onPressed: () {
                    Navigator.of(context).pop();
                    vm.setRead(notice, read: false);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
