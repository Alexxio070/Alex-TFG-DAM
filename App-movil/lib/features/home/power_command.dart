// Aviso para las macros que apagan o reinician el PC.

const kPowerWarning =
    'Este comando apaga o reinicia el PC. Si se apaga, no podrás volver a encenderlo desde el móvil.';

final _powerCommand = RegExp(r'\b(shutdown|poweroff|reboot|halt|init\s+[06])\b');

/// Indica si [command] parece apagar o reiniciar el PC.
bool isPowerCommand(String command) => _powerCommand.hasMatch(command);
