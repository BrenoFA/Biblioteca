/// Modelo que representa um livro retornado pela Open Library Search API.
class BookSearchItem {
  const BookSearchItem({
    required this.workKey,
    required this.title,
    required this.authors,
    this.firstPublishYear,
    this.coverId,
    this.editionCount,
    this.isbn,
    this.subjects = const [],
  });

  /// Chave única da obra na Open Library (ex.: "/works/OL27448W").
  final String workKey;

  /// Título principal da obra.
  final String title;

  /// Lista de autores retornados pela API (pode vir vazia).
  final List<String> authors;

  /// Ano da primeira publicação, quando disponível.
  final int? firstPublishYear;

  /// Identificador da capa na Covers API da Open Library.
  final int? coverId;

  /// Quantidade de edições registradas na Open Library.
  final int? editionCount;

  /// Primeiro ISBN associado à obra, quando informado.
  final String? isbn;

  /// Assuntos/gêneros retornados na busca.
  final List<String> subjects;

  /// Constrói um [BookSearchItem] a partir de um item do array `docs` do JSON.
  factory BookSearchItem.fromSearchJson(Map<String, dynamic> json) {
    final rawKey = (json['key'] as String?)?.trim() ?? '';
    final rawTitle = (json['title'] as String?)?.trim();
    final rawAuthors = json['author_name'];
    final authors = rawAuthors is List
        ? rawAuthors
            .whereType<String>()
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : <String>[];

    final rawCover = json['cover_i'];
    final coverId = rawCover is int && rawCover > 0 ? rawCover : null;

    final rawIsbn = json['isbn'];
    String? firstIsbn;
    if (rawIsbn is List) {
      for (final item in rawIsbn) {
        if (item is String && item.trim().isNotEmpty) {
          firstIsbn = item.trim();
          break;
        }
      }
    }

    final rawSubjects = json['subject'];
    final subjects = rawSubjects is List
        ? rawSubjects
            .whereType<String>()
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .take(8)
            .toList()
        : <String>[];

    return BookSearchItem(
      workKey: rawKey,
      title: (rawTitle == null || rawTitle.isEmpty)
          ? 'Título não informado'
          : rawTitle,
      authors: authors,
      firstPublishYear:
          json['first_publish_year'] is int ? json['first_publish_year'] as int : null,
      coverId: coverId,
      editionCount:
          json['edition_count'] is int ? json['edition_count'] as int : null,
      isbn: firstIsbn,
      subjects: subjects,
    );
  }

  /// Texto formatado para exibir a autoria na interface.
  String get authorsDisplay =>
      authors.isEmpty ? 'Autoria não informada' : authors.join(', ');

  /// Retorna o identificador curto da obra (ex.: "OL27448W").
  String get shortWorkId {
    if (workKey.startsWith('/works/')) {
      return workKey.substring('/works/'.length);
    }
    return workKey;
  }

  /// Monta a URL da capa na Open Library Covers API (`S`, `M` ou `L`).
  String? coverUrl({String size = 'M'}) {
    if (coverId == null || coverId! <= 0) return null;
    return 'https://covers.openlibrary.org/b/id/$coverId-$size.jpg';
  }

  /// URL pública da obra no site da Open Library.
  String get openLibraryUrl => 'https://openlibrary.org$workKey';
}
