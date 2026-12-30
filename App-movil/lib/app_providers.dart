// Lista única de providers y ViewModels de la app, compartida por main.dart (repositorios reales)
// y los tests (repositorios falsos).

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'data/repositories/agent_finder.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/macro_repository.dart';
import 'data/repositories/metrics_repository.dart';
import 'data/repositories/notes_repository.dart';
import 'data/repositories/notice_repository.dart';
import 'data/repositories/notice_service.dart';
import 'data/repositories/rule_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'data/repositories/shared_text_source.dart';
import 'data/repositories/terminal_repository.dart';
import 'data/repositories/token_storage.dart';
import 'features/auth/auth_viewmodel.dart';
import 'features/home/home_viewmodel.dart';
import 'features/metrics/metrics_viewmodel.dart';
import 'features/notes/shared_text_viewmodel.dart';
import 'features/notices/notice_receiver.dart';
import 'features/notices/notice_status_viewmodel.dart';
import 'features/pairing/agent_locator.dart';
import 'features/settings/settings_viewmodel.dart';
import 'features/shell/shell_viewmodel.dart';
import 'features/terminal/terminal_tabs_viewmodel.dart';

/// Registra los repositorios recibidos y los ViewModels que dependen de ellos. Los repositorios que
/// necesitan leer otros providers (ajustes, sesión) se reciben como constructores que reciben el
/// [BuildContext].
List<SingleChildWidget> buildProviders({
  required AuthRepository Function(BuildContext) authRepositoryBuilder,
  required TokenStorage tokenStorage,
  required MacroRepository Function(BuildContext) macroRepositoryBuilder,
  required NotesRepository Function(BuildContext) notesRepositoryBuilder,
  required TerminalRepository Function(BuildContext) terminalRepositoryBuilder,
  required SettingsRepository settingsRepository,
  required MetricsRepository Function(BuildContext) metricsRepositoryBuilder,
  required NoticeRepository Function(BuildContext) noticeRepositoryBuilder,
  required NoticeService noticeService,
  required RuleRepository Function(BuildContext) ruleRepositoryBuilder,
  required AgentFinder agentFinder,
  required SharedTextSource sharedTextSource,
}) {
  return [
    Provider<TokenStorage>(create: (_) => tokenStorage),
    Provider<AgentFinder>(create: (_) => agentFinder),
    Provider<SettingsRepository>(create: (_) => settingsRepository),
    ChangeNotifierProvider(
      create: (context) => SettingsViewModel(context.read<SettingsRepository>()),
    ),
    Provider<AuthRepository>(create: authRepositoryBuilder),
    ChangeNotifierProvider(
      create: (context) {
        final settings = context.read<SettingsViewModel>();
        return AuthViewModel(
          context.read<AuthRepository>(),
          context.read<TokenStorage>(),
          onForgetDevice: () async {
            await settings.setAgentAddress(kDefaultAgentAddress);
            await settings.setFingerprint('');
            await settings.setIrohId('');
            await settings.setPaired(false);
            await settings.setLastNoticeId(null);
          },
          onSessionLost: (reason) {
            if (!settings.receiveNotices) return;
            noticeService.show(
              id: kSessionLostNoticeId,
              title: 'Has dejado de recibir avisos',
              message: reason,
            );
          },
          isPaired: () => settings.paired,
          markPaired: () => settings.setPaired(true),
          isCurrentAgent: settings.isCurrentAgent,
          saveAgent: settings.setAgent,
          relocate: AgentLocator(context.read<AgentFinder>(), settings).relocate,
        );
      },
    ),
    Provider<MetricsRepository>(create: metricsRepositoryBuilder),
    Provider<TerminalRepository>(create: terminalRepositoryBuilder),
    Provider<MacroRepository>(create: macroRepositoryBuilder),
    Provider<NotesRepository>(create: notesRepositoryBuilder),
    Provider<NoticeRepository>(create: noticeRepositoryBuilder),
    Provider<RuleRepository>(create: ruleRepositoryBuilder),
    Provider<NoticeService>(create: (_) => noticeService),
    Provider(
      // Sin esperar a una pantalla: con la app cerrada no se dibuja ninguna.
      lazy: false,
      create: (context) => NoticeReceiver(
        context.read<SettingsViewModel>(),
        () => context.read<AuthViewModel>(),
        context.read<NoticeRepository>(),
        noticeService,
      ),
      dispose: (_, receiver) => receiver.dispose(),
    ),
    ChangeNotifierProvider(
      create: (context) => NoticeStatusViewModel(
        context.read<SettingsViewModel>(),
        context.read<NoticeReceiver>(),
        noticeService,
      ),
    ),
    ChangeNotifierProvider(create: (_) => SharedTextViewModel(sharedTextSource)),
    ChangeNotifierProvider(create: (context) => ShellViewModel(context.read<AuthViewModel>())),
    ChangeNotifierProvider(
      create: (context) {
        final settings = context.read<SettingsViewModel>();
        return HomeViewModel(
          context.read<MacroRepository>(),
          context.read<AuthViewModel>(),
          openWindow: () => settings.termWindow,
          notifyOnFinish: () => settings.notifyOnFinish,
        );
      },
    ),
    ChangeNotifierProvider(
      create: (context) =>
          MetricsViewModel(context.read<MetricsRepository>(), context.read<AuthViewModel>()),
    ),
    ChangeNotifierProvider(
      create: (context) {
        final settings = context.read<SettingsViewModel>();
        return TerminalTabsViewModel(
          context.read<TerminalRepository>(),
          context.read<AuthViewModel>(),
          openWindow: () => settings.termWindow,
        );
      },
    ),
  ];
}
