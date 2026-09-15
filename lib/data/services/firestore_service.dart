import 'package:cloud_firestore/cloud_firestore.dart';

/// Referencias a las colecciones de Firestore del usuario.
class FirestoreService {
  FirestoreService(this._db);

  final FirebaseFirestore _db;

  // Usamos un ID fijo de "usuario" para el desarrollo.
  // Cuando añadas autenticación real, sustitúyelo por el UID del usuario.
  static const String _userId = 'local_user';

  DocumentReference<Map<String, dynamic>> get _user =>
      _db.collection('users').doc(_userId);

  CollectionReference<Map<String, dynamic>> get budgets =>
      _user.collection('budgets');

  CollectionReference<Map<String, dynamic>> get expenses =>
      _user.collection('expenses');

  CollectionReference<Map<String, dynamic>> get recurring =>
      _user.collection('recurring');
}
