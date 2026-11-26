import 'dart:math';

final _random = Random();

/// Id único generado en el cliente (no depende del servidor ni de la red):
/// instante en microsegundos + 4 caracteres al azar.
String newId() {
  final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final salt = _random.nextInt(1 << 20).toRadixString(36).padLeft(4, '0');
  return '$stamp$salt';
}
