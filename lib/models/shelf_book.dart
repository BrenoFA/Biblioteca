import 'package:cloud_firestore/cloud_firestore.dart';

import 'book_search_item.dart';

/// Status possíveis para um livro na estante do clube de leitura.
enum ReadingStatus {
  toRead('Para ler'),
  read('Lido');

  const ReadingStatus(this.label);
  final String label;

  /// Converte o texto salvo no Firestore para [ReadingStatus].
  static ReadingStatus fromLabel(String? value) {
    if (value == ReadingStatus.read.label) {
      return ReadingStatus.read;
    }
    return ReadingStatus.toRead;
  }

  /// Alterna entre "Para ler" e "Lido".
  ReadingStatus get toggled =>
      this == ReadingStatus.toRead ? ReadingStatus.read : ReadingStatus.toRead;
}

/// Modelo de um livro salvo na coleção pessoal do usuário no Cloud Firestore.
class ShelfBook {
  const ShelfBook({
    required this.id,
    required this.uid,
    required this.workKey,
    required this.title,
    required this.authors,
    required this.note,
    required this.status,
    this.coverId,
    this.firstPublishYear,
    this.createdAt,
    this.updatedAt,
  });

  /// ID do documento no Firestore.
  final String id;

  /// UID do usuário dono do registro no Firebase Authentication.
  final String uid;

  /// Referência da obra na Open Library (ex.: "/works/OL27448W").
  final String workKey;

  /// Título do livro.
  final String title;

  /// Autores do livro.
  final List<String> authors;

  /// Identificador da capa na Open Library.
  final int? coverId;

  /// Ano da primeira publicação.
  final int? firstPublishYear;

  /// Nota pessoal explicando por que o livro merece entrar na roda de leitura.
  final String note;

  /// Status atual ("Para ler" ou "Lido").
  final ReadingStatus status;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  String get authorsDisplay =>
      authors.isEmpty ? 'Autoria não informada' : authors.join(', ');

  String? coverUrl({String size = 'M'}) {
    if (coverId == null || coverId! <= 0) return null;
    return 'https://covers.openlibrary.org/b/id/$coverId-$size.jpg';
  }

  /// Converte um documento do Firestore para [ShelfBook].
  factory ShelfBook.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return ShelfBook.fromMap(doc.id, data);
  }

  /// Converte um mapa genérico para [ShelfBook] (útil também em testes).
  factory ShelfBook.fromMap(String id, Map<String, dynamic> data) {
    final rawAuthors = data['authors'];
    final authors = rawAuthors is List
        ? rawAuthors.whereType<String>().toList()
        : <String>[];

    DateTime? parseDate(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is DateTime) return value;
      return null;
    }

    return ShelfBook(
      id: id,
      uid: (data['uid'] as String?) ?? '',
      workKey: (data['workKey'] as String?) ?? '',
      title: (data['title'] as String?) ?? 'Sem título',
      authors: authors,
      coverId: data['coverId'] is int ? data['coverId'] as int : null,
      firstPublishYear: data['firstPublishYear'] is int
          ? data['firstPublishYear'] as int
          : null,
      note: (data['note'] as String?) ?? '',
      status: ReadingStatus.fromLabel(data['status'] as String?),
      createdAt: parseDate(data['createdAt']),
      updatedAt: parseDate(data['updatedAt']),
    );
  }

  /// Serializa os dados para gravação no Cloud Firestore.
  Map<String, dynamic> toFirestoreMap({bool isNew = false}) {
    return {
      'uid': uid,
      'workKey': workKey,
      'title': title,
      'authors': authors,
      'coverId': coverId,
      'firstPublishYear': firstPublishYear,
      'note': note,
      'status': status.label,
      if (isNew) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// Permite abrir a ficha detalhada a partir de um livro salvo na estante.
  BookSearchItem toSearchItem() {
    return BookSearchItem(
      workKey: workKey,
      title: title,
      authors: authors,
      coverId: coverId,
      firstPublishYear: firstPublishYear,
    );
  }
}
