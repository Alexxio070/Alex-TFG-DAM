// Estructura común de la app con sesión: barra superior, sección activa y menú lateral deslizable.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/confirm_card.dart';
import '../../data/repositories/notes_repository.dart';
import '../auth/auth_viewmodel.dart';
import '../home/home_view.dart';
import '../home/run_history_view.dart';
import '../metrics/metrics_view.dart';
import '../notes/note_form_view.dart';
import '../notes/notes_view.dart';
import '../notes/notes_viewmodel.dart';
import '../notes/shared_text_viewmodel.dart';
import '../notices/notice_help_view.dart';
import '../notices/notice_status_viewmodel.dart';
import '../notices/notices_view.dart';
import '../rules/rules_view.dart';
import '../settings/settings_view.dart';
import '../terminal/terminal_view.dart';
import 'shell_viewmodel.dart';
import 'widgets/app_drawer.dart';
import '../../core/widgets/app_top_bar.dart';

const _edgeDragWidth = 24.0;
const _flingVelocity = 365 / kDrawerWidth;
const _sessionCheckInterval = Duration(seconds: 10);

/// Muestra la sección de [ShellViewModel] y gestiona el menú: botón, arrastre desde el borde y
/// cierre. Con la app en primer plano comprueba cada pocos segundos que la sesión sigue abierta.
/// Abre una nota nueva con cada texto compartido desde otra app.
class ShellView extends StatefulWidget {
  const ShellView({super.key});

  @override
  State<ShellView> createState() => _ShellViewState();
}

class _ShellViewState extends State<ShellView> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  )..addStatusListener((_) => setState(() {}));

  late final Animation<Offset> _slide = Tween(
    begin: const Offset(-1, 0),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _controller, curve: const Cubic(0.2, 0.8, 0.2, 1)));

  late final Animation<double> _scrimOpacity = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0, 240 / 280, curve: Curves.ease),
  );

  bool _edgeDragging = false;

  late final AuthViewModel _auth = context.read<AuthViewModel>();
  late final AppLifecycleListener _lifecycle;
  late final NoticeStatusViewModel _notices = context.read<NoticeStatusViewModel>();
  late final SharedTextViewModel _shared = context.read<SharedTextViewModel>();
  final _openShared = <String>{};
  int _notesVersion = 0;
  Timer? _sessionTimer;

  @override
  void initState() {
    super.initState();
    _startSessionChecks();
    _notices.addListener(_showNoticeWarning);
    _showNoticeWarning();
    _shared.addListener(_showShared);
    _showShared();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _auth.checkSession();
        _startSessionChecks();
      },
      onPause: () => _sessionTimer?.cancel(),
    );
  }

  void _showNoticeWarning() {
    final warning = _notices.takeWarning();
    if (warning == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showConfirmCard(
        context,
        title: warning.title,
        body: warning.body,
        cancelLabel: 'Cerrar',
        confirmLabel: warning.canAllow ? 'Permitir' : 'Ver ayuda',
        confirmColor: context.tokens.accent,
        onConfirm: () => warning.canAllow ? _notices.askPermission() : showNoticeHelp(context),
      );
    });
  }

  void _showShared() {
    for (final text in _shared.pending) {
      if (!_openShared.add(text)) continue;
      WidgetsBinding.instance.addPostFrameCallback((_) => _openSharedNote(text));
    }
  }

  // Se abre encima de lo que hubiera, para no perder otro formulario a medias. Si se pierde la
  // sesión, la ruta no termina y el texto sigue pendiente para la siguiente.
  Future<void> _openSharedNote(String text) async {
    if (!mounted) return;
    final saved = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => ChangeNotifierProvider(
          create: (context) => NotesViewModel(context.read<NotesRepository>(), _auth),
          child: Consumer<NotesViewModel>(
            builder: (_, vm, _) => NoteFormView(vm: vm, initialText: text),
          ),
        ),
      ),
    );
    _shared.remove(text);
    _openShared.remove(text);
    if (saved != true || !mounted) return;
    setState(() => _notesVersion++);
    if (ModalRoute.of(context)!.isCurrent) context.read<ShellViewModel>().select(Section.notes);
  }

  void _startSessionChecks() {
    _sessionTimer?.cancel();
    _sessionTimer = Timer.periodic(_sessionCheckInterval, (_) => _auth.checkSession());
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    _notices.removeListener(_showNoticeWarning);
    _shared.removeListener(_showShared);
    _lifecycle.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _dragUpdate(DragUpdateDetails details) {
    _controller.value += (details.primaryDelta ?? 0) / kDrawerWidth;
  }

  void _dragEnd(DragEndDetails details) {
    final velocity = (details.primaryVelocity ?? 0) / kDrawerWidth;
    if (velocity.abs() > _flingVelocity) {
      _controller.fling(velocity: velocity);
    } else if (_controller.value > 0.5) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  void _edgeDragEnd(DragEndDetails details) {
    setState(() => _edgeDragging = false);
    _dragEnd(details);
  }

  void _select(ShellViewModel vm, Section section) {
    vm.select(section);
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ShellViewModel>();
    final t = context.tokens;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final closed = _controller.isDismissed;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      ),
      child: PopScope(
        canPop: closed,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _controller.reverse();
        },
        child: Scaffold(
          backgroundColor: t.bg,
          body: Stack(
            children: [
              Column(
                children: [
                  AppTopBar(
                    title: vm.active.label,
                    onIcon: _controller.forward,
                    trailing: switch (vm.active) {
                      Section.home => TopBarButton(
                        icon: AppIcon.history,
                        label: 'Historial de macros',
                        onTap: () => showRunHistory(context),
                      ),
                      Section.notices => TopBarButton(
                        icon: AppIcon.rules,
                        label: 'Reglas de alerta',
                        onTap: () => showRules(context),
                      ),
                      _ => null,
                    },
                  ),
                  Expanded(
                    child: switch (vm.active) {
                      Section.home => const HomeView(),
                      Section.metrics => const MetricsView(),
                      Section.notes => NotesView(key: ValueKey(_notesVersion)),
                      Section.notices => const NoticesView(),
                      Section.terminal => const TerminalView(),
                      Section.settings => const SettingsView(),
                    },
                  ),
                ],
              ),
              if (!closed)
                FadeTransition(
                  key: const ValueKey('scrim'),
                  opacity: _scrimOpacity,
                  child: Semantics(
                    button: true,
                    label: 'Cerrar menú',
                    child: GestureDetector(
                      onTap: _controller.reverse,
                      onHorizontalDragUpdate: _dragUpdate,
                      onHorizontalDragEnd: _dragEnd,
                      child: Container(color: kScrim),
                    ),
                  ),
                ),
              if (!closed)
                Align(
                  key: const ValueKey('drawer'),
                  alignment: Alignment.centerLeft,
                  child: SlideTransition(
                    position: _slide,
                    child: GestureDetector(
                      onHorizontalDragUpdate: _dragUpdate,
                      onHorizontalDragEnd: _dragEnd,
                      child: AppDrawer(
                        active: vm.active,
                        connected: vm.connected,
                        onSelect: (s) => _select(vm, s),
                        onClose: _controller.reverse,
                      ),
                    ),
                  ),
                ),
              if (closed || _edgeDragging)
                Positioned(
                  key: const ValueKey('edge'),
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: _edgeDragWidth,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onHorizontalDragStart: (_) => setState(() => _edgeDragging = true),
                    onHorizontalDragUpdate: _dragUpdate,
                    onHorizontalDragEnd: _edgeDragEnd,
                    onHorizontalDragCancel: () => setState(() => _edgeDragging = false),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
