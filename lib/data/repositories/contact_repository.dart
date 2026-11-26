import 'package:contador/domain/models/contact.dart';

/// Las escrituras terminan en cuanto quedan en cola localmente; no esperan la
/// confirmación del servidor (las lecturas ya incluyen lo pendiente).
abstract class ContactRepository {
  /// Todos los contactos por nombre, en vivo.
  Stream<List<Contact>> watchAll();

  /// Todos los contactos por nombre, una sola vez.
  Future<List<Contact>> getAll();

  /// Guarda el contacto y devuelve su id (nuevo si `contact.id` está vacío).
  Future<String> save(Contact contact);

  Future<void> delete(String id);
}
