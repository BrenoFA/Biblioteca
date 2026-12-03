import 'package:flutter/material.dart';

import '../models/book_search_item.dart';
import '../services/open_library_service.dart';
import '../services/shelf_service.dart';
import '../widgets/book_cover_image.dart';
import 'book_details_screen.dart';

/// Tela de busca de livros na Open Library por título ou autor.
class SearchBooksScreen extends StatefulWidget {
  const SearchBooksScreen({
    super.key,
    required this.openLibraryService,
    required this.shelfService,
  });

  final OpenLibraryService openLibraryService;
  final ShelfService shelfService;

  @override
  State<SearchBooksScreen> createState() => _SearchBooksScreenState();
}

class _SearchBooksScreenState extends State<SearchBooksScreen>
    with AutomaticKeepAliveClientMixin {
  final _formKey = GlobalKey<FormState>();
  final _searchController = TextEditingController();

  OpenLibrarySearchFilter _filter = OpenLibrarySearchFilter.all;
  bool _isLoading = false;
  bool _hasSearched = false;
  String? _errorMessage;
  String _lastQuery = '';
  List<BookSearchItem> _results = const [];

  static const _suggestions = [
    'Dom Casmurro',
    'Machado de Assis',
    'O Pequeno Príncipe',
    'Capitães da Areia',
    '1984',
  ];

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _performSearch([String? overrideQuery]) async {
    if (overrideQuery != null) {
      _searchController.text = overrideQuery;
    }

    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final query = _searchController.text.trim();
    setState(() {
      _isLoading = true;
      _hasSearched = true;
      _errorMessage = null;
      _lastQuery = query;
    });

    try {
      final books = await widget.openLibraryService.searchBooks(
        query,
        filter: _filter,
      );
      if (!mounted) return;
      setState(() {
        _results = books;
      });
    } on OpenLibraryException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _results = const [];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'Erro inesperado ao consultar a Open Library. Tente novamente.';
        _results = const [];
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _openDetails(BookSearchItem book) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BookDetailsScreen(
          book: book,
          openLibraryService: widget.openLibraryService,
          shelfService: widget.shelfService,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        onFieldSubmitted: (_) => _performSearch(),
                        decoration: InputDecoration(
                          hintText: 'Busque por título ou autor...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Limpar busca',
                                  onPressed: () {
                                    setState(() {
                                      _searchController.clear();
                                      _hasSearched = false;
                                      _errorMessage = null;
                                      _results = const [];
                                    });
                                  },
                                  icon: const Icon(Icons.close_rounded),
                                ),
                        ),
                        onChanged: (_) => setState(() {}),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Digite um título ou autor para pesquisar.';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: _isLoading ? null : () => _performSearch(),
                        child: const Text('Buscar'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: OpenLibrarySearchFilter.values.map((option) {
                    final selected = _filter == option;
                    return ChoiceChip(
                      label: Text(option.label),
                      selected: selected,
                      onSelected: (_) {
                        setState(() => _filter = option);
                        if (_searchController.text.trim().isNotEmpty) {
                          _performSearch();
                        }
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _buildBody(theme, colorScheme),
        ),
      ],
    );
  }

  Widget _buildBody(ThemeData theme, ColorScheme colorScheme) {
    if (_isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 14),
              Text('Consultando o acervo da Open Library...'),
            ],
          ),
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_rounded,
                size: 52,
                color: colorScheme.error,
              ),
              const SizedBox(height: 12),
              Text(
                'Não foi possível buscar os livros',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => _performSearch(),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      );
    }

    if (!_hasSearched) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Icon(
            Icons.local_library_outlined,
            size: 60,
            color: colorScheme.primary,
          ),
          const SizedBox(height: 12),
          Text(
            'Descubra a próxima leitura do clube',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Pesquise por título ou autor na Open Library, abra a ficha da obra e salve sua indicação na estante pessoal.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Sugestões rápidas para testar:',
            textAlign: TextAlign.center,
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: _suggestions
                .map(
                  (term) => ActionChip(
                    avatar: const Icon(Icons.search_rounded, size: 16),
                    label: Text(term),
                    onPressed: () => _performSearch(term),
                  ),
                )
                .toList(),
          ),
        ],
      );
    }

    if (_results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.search_off_rounded,
                size: 52,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                'Nenhum resultado para "$_lastQuery"',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Tente buscar outro termo ou altere o filtro entre Tudo, Título e Autor.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: _results.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final book = _results[index];
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _openDetails(book),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BookCoverImage(
                    coverUrl: book.coverUrl(size: 'M'),
                    title: book.title,
                    width: 60,
                    height: 90,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          book.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          book.authorsDisplay,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            if (book.firstPublishYear != null)
                              _MetaPill(
                                icon: Icons.calendar_today_outlined,
                                label: 'Ano: ${book.firstPublishYear}',
                              ),
                            if (book.editionCount != null)
                              _MetaPill(
                                icon: Icons.layers_outlined,
                                label: '${book.editionCount} edições',
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: colorScheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}
