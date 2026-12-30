// Punto de entrada de la app: decide qué implementación real de cada repositorio se usa (agente
// por HTTPS o iroh, ajustes y token en el móvil) y arranca la app.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'app_providers.dart';
import 'data/agent_api.dart';
import 'data/agent_macro_repository.dart';
import 'data/agent_notes_repository.dart';
import 'data/agent_notice_repository.dart';
import 'data/agent_rule_repository.dart';
import 'data/agent_terminal_repository.dart';
import 'data/connection_mode_auth_repository.dart';
import 'data/connection_mode_metrics_repository.dart';
import 'data/http/http_agent_api.dart';
import 'data/http/http_auth_repository.dart';
import 'data/http/http_metrics_repository.dart';
import 'data/iroh/iroh_agent_api.dart';
import 'data/iroh/iroh_auth_repository.dart';
import 'data/iroh/iroh_connection.dart';
import 'data/iroh/iroh_metrics_repository.dart';
import 'data/local/android_notice_service.dart';
import 'data/local/android_shared_text_source.dart';
import 'data/local/mdns_agent_finder.dart';
import 'data/local/secure_token_storage.dart';
import 'data/local/shared_preferences_settings_repository.dart';
import 'features/auth/auth_viewmodel.dart';
import 'features/settings/settings_viewmodel.dart';

/// Crea los repositorios y monta [SysmoteApp] con todos los providers.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settingsRepository = SharedPreferencesSettingsRepository();
  final tokenStorage = SecureTokenStorage();

  // Una sola conexión iroh compartida por todos los repositorios.
  IrohConnection? irohConnection;
  IrohConnection connectionFor(SettingsViewModel settings) =>
      irohConnection ??= IrohConnection(() => settings.irohId);

  // Inicio, Terminal, notas, avisos y reglas, por la conexión elegida en Ajustes.
  AgentApi Function() apiFor(BuildContext context) {
    final settings = context.read<SettingsViewModel>();
    final auth = context.read<AuthViewModel>();
    final local = HttpAgentApi(
      () => settings.agentAddress,
      () => settings.fingerprint,
      () => auth.token,
    );
    final iroh = IrohAgentApi(connectionFor(settings), () => auth.token);
    return () => settings.connectionMode == ConnectionMode.iroh ? iroh : local;
  }

  runApp(
    MultiProvider(
      providers: buildProviders(
        authRepositoryBuilder: (context) {
          final settings = context.read<SettingsViewModel>();
          return ConnectionModeAuthRepository(
            connectionMode: () => settings.connectionMode,
            local: HttpAuthRepository(
              () => settings.agentAddress,
              () => settings.fingerprint,
              tokenStorage,
            ),
            iroh: IrohAuthRepository(connectionFor(settings), tokenStorage),
          );
        },
        tokenStorage: tokenStorage,
        macroRepositoryBuilder: (context) => AgentMacroRepository(apiFor(context)),
        notesRepositoryBuilder: (context) => AgentNotesRepository(apiFor(context)),
        terminalRepositoryBuilder: (context) => AgentTerminalRepository(apiFor(context)),
        settingsRepository: settingsRepository,
        metricsRepositoryBuilder: (context) {
          final settings = context.read<SettingsViewModel>();
          final auth = context.read<AuthViewModel>();
          return ConnectionModeMetricsRepository(
            connectionMode: () => settings.connectionMode,
            local: HttpMetricsRepository(
              () => settings.agentAddress,
              () => settings.fingerprint,
              () => auth.token,
            ),
            iroh: IrohMetricsRepository(connectionFor(settings), () => auth.token),
          );
        },
        noticeRepositoryBuilder: (context) => AgentNoticeRepository(apiFor(context)),
        noticeService: AndroidNoticeService(),
        ruleRepositoryBuilder: (context) => AgentRuleRepository(apiFor(context)),
        agentFinder: MdnsAgentFinder(),
        sharedTextSource: AndroidSharedTextSource(),
      ),
      child: const SysmoteApp(),
    ),
  );
}
