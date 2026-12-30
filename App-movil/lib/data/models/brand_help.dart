// Ajustes que evitan que cada fabricante cierre la app en segundo plano, según lo recogido en
// doc/ui/segundo-plano.md.

/// Pasos para que un móvil de [name] no corte los avisos.
class BrandHelp {
  const BrandHelp(this.name, this.steps, {this.hasAutostartScreen = false});

  final String name;
  final List<String> steps;

  /// Se puede intentar abrir directamente su pantalla de inicio automático.
  final bool hasAutostartScreen;
}

const _battery = 'En los ajustes de la app, quita las restricciones de batería.';
const _lock = 'En recientes, bloquea la app con el candado para que no se cierre.';

const _generic = BrandHelp('este móvil', [
  _battery,
  'Si el móvil tiene «Inicio automático», actívalo para Sysmote.',
]);

const _brands = {
  'xiaomi': BrandHelp('Xiaomi', [
    'Activa el inicio automático de Sysmote.',
    'En los ajustes de la app, pon el ahorro de batería en «Sin restricciones».',
    _lock,
  ], hasAutostartScreen: true),
  'samsung': BrandHelp('Samsung', [
    _battery,
    'En los ajustes de batería del móvil, saca Sysmote de las apps en suspensión.',
  ]),
  'huawei': BrandHelp('Huawei', [
    'En los ajustes de batería, abre el inicio de aplicaciones, pon Sysmote en manual y activa todas '
        'las opciones.',
    _battery,
  ]),
  'oppo': BrandHelp('Oppo', [
    'En los ajustes de la app, permite el inicio automático.',
    _battery,
    _lock,
  ]),
  'vivo': BrandHelp('Vivo', [
    'En los ajustes de aplicaciones del móvil, permite el inicio automático de Sysmote.',
    _battery,
    _lock,
  ]),
  'oneplus': BrandHelp('OnePlus', [
    _battery,
    _lock,
    'Revísalo de vez en cuando: algunos móviles deshacen el ajuste de batería.',
  ]),
};

/// La ayuda del fabricante que da Android, o una general si no es de los conocidos.
BrandHelp helpForManufacturer(String manufacturer) =>
    _brands[manufacturer.toLowerCase()] ?? _generic;
