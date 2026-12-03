/// Detalhes complementares de uma obra obtidos na Open Library Works API.
class BookWorkDetails {
  const BookWorkDetails({
    required this.workKey,
    required this.title,
    this.description,
    this.subjects = const [],
    this.subjectPlaces = const [],
    this.subjectTimes = const [],
    this.coverId,
  });

  final String workKey;
  final String title;
  final String? description;
  final List<String> subjects;
  final List<String> subjectPlaces;
  final List<String> subjectTimes;
  final int? coverId;

  /// Converte o JSON de `/works/{id}.json` para [BookWorkDetails].
  ///
  /// Na Open Library, o campo `description` pode vir tanto como `String`
  /// quanto como um objeto `{ "type": "/type/text", "value": "..." }`.
  factory BookWorkDetails.fromWorkJson(Map<String, dynamic> json) {
    String? parsedDescription;
    final rawDescription = json['description'];
    if (rawDescription is String) {
      final trimmed = rawDescription.trim();
      if (trimmed.isNotEmpty) parsedDescription = trimmed;
    } else if (rawDescription is Map<String, dynamic>) {
      final value = rawDescription['value'];
      if (value is String && value.trim().isNotEmpty) {
        parsedDescription = value.trim();
      }
    }

    int? validCoverId;
    final rawCovers = json['covers'];
    if (rawCovers is List) {
      for (final item in rawCovers) {
        if (item is int && item > 0) {
          validCoverId = item;
          break;
        }
      }
    }

    List<String> parseStringList(dynamic raw, {int limit = 12}) {
      if (raw is! List) return const [];
      return raw
          .whereType<String>()
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet()
          .take(limit)
          .toList();
    }

    return BookWorkDetails(
      workKey: (json['key'] as String?)?.trim() ?? '',
      title: (json['title'] as String?)?.trim() ?? '',
      description: parsedDescription,
      subjects: parseStringList(json['subjects'], limit: 12),
      subjectPlaces: parseStringList(json['subject_places'], limit: 6),
      subjectTimes: parseStringList(json['subject_times'], limit: 6),
      coverId: validCoverId,
    );
  }
}
