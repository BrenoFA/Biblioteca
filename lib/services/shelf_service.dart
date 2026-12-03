import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/book_search_item.dart';
import '../models/shelf_book.dart';

/// Exceção amigável para operações no Cloud Firestore.
class ShelfException implements Exception {
  const ShelfException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Serviço CRUD para a estante pessoal do usuário no Cloud Firestore.
///
/// Todos os registros ficam isolados em `users/{uid}/books/{bookId}` e também
/// carregam o campo `uid`, garantindo proteção pelas regras do Firestore.
class ShelfService {
  ShelfService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestoreOverride = firestore,
        _authOverride = auth;

  final FirebaseFirestore? _firestoreOverride;
  final FirebaseAuth? _authOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw const ShelfException(
        'Você precisa estar autenticado para acessar sua estante pessoal.',
      );
    }
    return uid;
  }

  CollectionReference<Map<String, dynamic>> _userBooksCollection(String uid) {
    return _firestore.collection('users').doc(uid).collection('books');
  }

  /// Converte `/works/OL45804W` em um ID seguro de documento (`OL45804W`).
  static String documentIdFromWorkKey(String workKey) {
    final cleaned = workKey.replaceFirst('/works/', '').replaceAll('/', '_').trim();
    return cleaned.isEmpty ? 'book_unknown' : cleaned;
  }

  /// Observa em tempo real todos os livros da estante do usuário logado.
  Stream<List<ShelfBook>> watchUserShelf() {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      return Stream.error(
        const ShelfException(
          'A estante pessoal só fica disponível para usuários autenticados.',
        ),
      );
    }

    return _userBooksCollection(uid)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(ShelfBook.fromFirestore)
              .toList(growable: false),
        );
  }

  /// Observa se uma obra específica já foi salva na estante do usuário.
  Stream<ShelfBook?> watchBookByWorkKey(String workKey) {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      return Stream.value(null);
    }

    final docId = documentIdFromWorkKey(workKey);
    return _userBooksCollection(uid).doc(docId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return ShelfBook.fromFirestore(doc);
    });
  }

  /// Salva um novo livro na estante pessoal (ou atualiza caso já exista).
  Future<void> saveBook({
    required BookSearchItem book,
    required String note,
    required ReadingStatus status,
  }) async {
    final uid = _requireUid();
    final docId = documentIdFromWorkKey(book.workKey);
    final docRef = _userBooksCollection(uid).doc(docId);

    try {
      final existing = await docRef.get();
      final shelfBook = ShelfBook(
        id: docId,
        uid: uid,
        workKey: book.workKey,
        title: book.title,
        authors: book.authors,
        coverId: book.coverId,
        firstPublishYear: book.firstPublishYear,
        note: note.trim(),
        status: status,
      );

      if (existing.exists) {
        await docRef.update(shelfBook.toFirestoreMap(isNew: false));
      } else {
        await docRef.set(shelfBook.toFirestoreMap(isNew: true));
      }
    } on FirebaseException catch (e) {
      throw ShelfException(_mapFirestoreError(e));
    }
  }

  /// Atualiza a nota e o status de um livro já salvo na estante.
  Future<void> updateBook({
    required String bookId,
    required String note,
    required ReadingStatus status,
  }) async {
    final uid = _requireUid();
    try {
      await _userBooksCollection(uid).doc(bookId).update({
        'uid': uid,
        'note': note.trim(),
        'status': status.label,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw ShelfException(_mapFirestoreError(e));
    }
  }

  /// Alterna rapidamente o status entre "Para ler" e "Lido".
  Future<void> toggleStatus(ShelfBook book) async {
    final uid = _requireUid();
    try {
      await _userBooksCollection(uid).doc(book.id).update({
        'uid': uid,
        'status': book.status.toggled.label,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw ShelfException(_mapFirestoreError(e));
    }
  }

  /// Exclui um livro da estante pessoal do usuário.
  Future<void> deleteBook(String bookId) async {
    final uid = _requireUid();
    try {
      await _userBooksCollection(uid).doc(bookId).delete();
    } on FirebaseException catch (e) {
      throw ShelfException(_mapFirestoreError(e));
    }
  }

  String _mapFirestoreError(FirebaseException e) {
    return switch (e.code) {
      'permission-denied' =>
        'Permissão negada pelo Firestore. Verifique as regras de segurança por UID.',
      'unavailable' =>
        'Firestore temporariamente indisponível. Verifique sua conexão.',
      _ => 'Erro ao acessar a estante na nuvem (${e.code}).',
    };
  }
}
