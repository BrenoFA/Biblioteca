import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/book_search_item.dart';
import '../models/book_work_details.dart';

/// Critério de busca aceito pela Open Library Search API.
enum OpenLibrarySearchFilter {
  all('Tudo'),
  title('Título'),
  author('Autor');

  const OpenLibrarySearchFilter(this.label);
  final String label;
}

/// Exceção amigável para falhas ao consultar a Open Library.
class OpenLibraryException implements Exception {
  const OpenLibraryException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Serviço responsável por consultar a API pública da Open Library via HTTP GET.
class OpenLibraryService {
  OpenLibraryService({http.Client? client}) : _client = client ?? http.Client();

  static const _host = 'openlibrary.org';
  static const _timeout = Duration(seconds: 15);
  static const _searchFields =
      'key,title,author_name,first_publish_year,cover_i,edition_count,isbn,subject';

  final http.Client _client;

  Map<String, String> get _headers {
    // Navegadores bloqueiam o cabeçalho User-Agent customizado em requisições XHR/Fetch.
    if (kIsWeb) {
      return const {'Accept': 'application/json'};
    }
    return const {
      'Accept': 'application/json',
      'User-Agent': 'ProximaPaginaIFRO/1.0 (atividade-mobile-flutter)',
    };
  }

  /// Pesquisa livros por termo geral, título ou autor.
  Future<List<BookSearchItem>> searchBooks(
    String query, {
    OpenLibrarySearchFilter filter = OpenLibrarySearchFilter.all,
    int limit = 25,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return const [];
    }

    final queryParameterName = switch (filter) {
      OpenLibrarySearchFilter.all => 'q',
      OpenLibrarySearchFilter.title => 'title',
      OpenLibrarySearchFilter.author => 'author',
    };

    final uri = Uri.https(_host, '/search.json', {
      queryParameterName: trimmed,
      'fields': _searchFields,
      'limit': '$limit',
    });

    final jsonMap = await _getJson(uri);
    final docs = jsonMap['docs'];
    if (docs is! List) {
      throw const OpenLibraryException(
        'Resposta inesperada da Open Library ao buscar livros.',
      );
    }

    return docs
        .whereType<Map<String, dynamic>>()
        .map(BookSearchItem.fromSearchJson)
        .where((book) => book.workKey.isNotEmpty)
        .toList();
  }

  /// Busca a ficha completa de uma obra específica pelo `workKey` (ex.: `/works/OL45804W`).
  Future<BookWorkDetails> fetchWorkDetails(String workKey) async {
    final normalizedKey =
        workKey.startsWith('/works/') ? workKey : '/works/$workKey';
    final uri = Uri.https(_host, '$normalizedKey.json');

    final jsonMap = await _getJson(uri);
    return BookWorkDetails.fromWorkJson(jsonMap);
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    try {
      final response =
          await _client.get(uri, headers: _headers).timeout(_timeout);

      if (response.statusCode != 200) {
        throw OpenLibraryException(
          'A Open Library respondeu com erro (${response.statusCode}). Tente novamente em instantes.',
        );
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        throw const OpenLibraryException(
          'Formato de dados inválido recebido da Open Library.',
        );
      }
      return decoded;
    } on TimeoutException {
      throw const OpenLibraryException(
        'A consulta demorou mais do que o esperado. Verifique sua conexão e tente novamente.',
      );
    } on http.ClientException {
      throw const OpenLibraryException(
        'Não foi possível conectar à Open Library. Verifique sua conexão com a internet e tente novamente.',
      );
    } on FormatException {
      throw const OpenLibraryException(
        'Não foi possível interpretar os dados retornados pela Open Library.',
      );
    } catch (e) {
      if (e is OpenLibraryException) rethrow;
      throw const OpenLibraryException(
        'Erro de conexão ao consultar a Open Library. Verifique sua internet e tente novamente.',
      );
    }
  }
}
