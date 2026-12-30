// Nombre del móvil, que la app envía al entrar para que la TUI diga qué dispositivo es.

import 'package:device_info_plus/device_info_plus.dart';

/// Nombre que se usa si no se puede leer el del móvil.
const kDefaultDeviceName = 'Móvil Android';

/// Fabricante y modelo del móvil, o [kDefaultDeviceName] si no se pueden leer (en los tests).
Future<String> readDeviceName() async {
  try {
    final info = await DeviceInfoPlugin().androidInfo;
    return '${info.manufacturer} ${info.model}'.trim();
  } catch (_) {
    return kDefaultDeviceName;
  }
}
