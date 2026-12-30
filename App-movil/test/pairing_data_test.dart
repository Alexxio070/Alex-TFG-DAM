// Tests de la lectura del QR de emparejamiento: qué se acepta y con qué aviso se rechaza lo demás.

import 'package:flutter_test/flutter_test.dart';
import 'package:sysmote/data/models/pairing_data.dart';

final _huella = 'a1' * 32;
final _iroh = 'b2' * 32;
const _codigo = 'K7QX-M2PD-9WTR-4HNB';
const _codigoValido = 'K7QX-M2PD-WWTR-4HNB';

String _uri({
  String v = '1',
  String dir = '192.168.1.20:8443',
  String? huella,
  String? iroh,
  String? codigo,
}) =>
    'sysmote://emparejar?v=$v&dir=$dir&huella=${huella ?? _huella}'
    '${iroh == null ? '' : '&iroh=$iroh'}${codigo == null ? '' : '&codigo=$codigo'}';

void main() {
  test('lee un QR de registro completo', () {
    final data = parsePairingUri(_uri(iroh: _iroh, codigo: _codigoValido));
    expect(data.address, '192.168.1.20:8443');
    expect(data.fingerprint, _huella);
    expect(data.irohId, _iroh);
    expect(data.code, _codigoValido);
  });

  test('sin código es el QR de volver a emparejar', () {
    final data = parsePairingUri(_uri(iroh: _iroh));
    expect(data.code, isNull);
    expect(data.irohId, _iroh);
  });

  test('sin iroh sigue siendo válido', () {
    expect(parsePairingUri(_uri(codigo: _codigoValido)).irohId, isNull);
  });

  test('guarda la huella y el identificador en minúsculas', () {
    final data = parsePairingUri(_uri(huella: _huella.toUpperCase(), iroh: _iroh.toUpperCase()));
    expect(data.fingerprint, _huella);
    expect(data.irohId, _iroh);
  });

  final rechazados = {
    'versión desconocida': (_uri(v: '2'), kQrVersionMessage),
    'sin versión': ('sysmote://emparejar?dir=1.2.3.4:8443&huella=$_huella', kQrVersionMessage),
    'huella corta': (_uri(huella: 'a1b2'), kDamagedQrMessage),
    'huella no hexadecimal': (_uri(huella: 'z' * 64), kDamagedQrMessage),
    'sin huella': ('sysmote://emparejar?v=1&dir=1.2.3.4:8443', kDamagedQrMessage),
    'dirección sin puerto': (_uri(dir: '192.168.1.20'), kDamagedQrMessage),
    'puerto imposible': (_uri(dir: '192.168.1.20:70000'), kDamagedQrMessage),
    'dirección con ruta': (_uri(dir: 'malo.com/x:8443'), kDamagedQrMessage),
    'dirección con usuario': (_uri(dir: 'pc@malo.com:8443'), kDamagedQrMessage),
    'iroh mal formado': (_uri(iroh: 'abc'), kDamagedQrMessage),
    'código mal formado': (_uri(codigo: _codigo), kDamagedQrMessage),
    'codificación rota': ('sysmote://emparejar?v=1&dir=%FF%FE', kDamagedQrMessage),
    'una web': ('https://ejemplo.com/?v=1&dir=1.2.3.4:8443&huella=$_huella', kForeignQrMessage),
    'otra acción': ('sysmote://otra?v=1', kForeignQrMessage),
    'una wifi': ('WIFI:T:WPA;S:casa;P:clave;;', kForeignQrMessage),
    'texto suelto': ('hola', kForeignQrMessage),
    'vacío': ('', kForeignQrMessage),
  };
  for (final MapEntry(key: caso, value: (texto, aviso)) in rechazados.entries) {
    test('rechaza $caso', () {
      expect(
        () => parsePairingUri(texto),
        throwsA(isA<PairingException>().having((e) => e.message, 'message', aviso)),
      );
    });
  }
}
