import 'package:contador/data/repositories/contact_repository.dart';
import 'package:contador/data/services/firestore_service.dart';
import 'package:contador/domain/models/contact.dart';

class FirestoreContactRepository implements ContactRepository {
  FirestoreContactRepository(this._service);

  final FirestoreService _service;

  @override
  Stream<List<Contact>> watchAll() => _service.contacts
      .orderBy('name')
      .snapshots()
      .map(
        (snap) => [
          for (final doc in snap.docs) Contact.fromMap(doc.id, doc.data()),
        ],
      );

  @override
  Future<List<Contact>> getAll() async {
    final snap = await _service.contacts.orderBy('name').get();
    return [for (final doc in snap.docs) Contact.fromMap(doc.id, doc.data())];
  }

  @override
  Future<String> save(Contact contact) async {
    // Sin id, se genera localmente para no depender del servidor.
    final doc = contact.id.isEmpty
        ? _service.contacts.doc()
        : _service.contacts.doc(contact.id);
    await dispatchWrite(doc.set(contact.toMap()));
    return doc.id;
  }

  @override
  Future<void> delete(String id) =>
      dispatchWrite(_service.contacts.doc(id).delete());
}
