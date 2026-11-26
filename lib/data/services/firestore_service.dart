import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Lanza una escritura de Firestore sin esperar la confirmación del servidor.
///
/// Firestore aplica la escritura en la caché local al instante y las lecturas
/// posteriores ya la incluyen; el `Future` solo termina cuando responde el
/// servidor, así que esperarlo bloquearía la app sin conexión.
Future<void> dispatchWrite(Future<void> write) {
  unawaited(
    write.catchError((Object e, StackTrace s) {
      debugPrint('Firestore write failed: $e');
    }),
  );
  return Future<void>.value();
}

/// Referencias a las colecciones de Firestore del usuario.
class FirestoreService {
  FirestoreService(this._db);

  final FirebaseFirestore _db;

  // Usamos un ID fijo de "usuario" para el desarrollo.
  // Cuando añadas autenticación real, sustitúyelo por el UID del usuario.
  static const String _userId = 'local_user';

  DocumentReference<Map<String, dynamic>> get _user =>
      _db.collection('users').doc(_userId);

  WriteBatch batch() => _db.batch();

  CollectionReference<Map<String, dynamic>> get budgets =>
      _user.collection('budgets');

  CollectionReference<Map<String, dynamic>> get expenses =>
      _user.collection('expenses');

  CollectionReference<Map<String, dynamic>> get recurring =>
      _user.collection('recurring');

  CollectionReference<Map<String, dynamic>> get debts =>
      _user.collection('debts');

  CollectionReference<Map<String, dynamic>> get contacts =>
      _user.collection('contacts');
}
