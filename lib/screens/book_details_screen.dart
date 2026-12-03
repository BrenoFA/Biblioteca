import 'package:flutter/material.dart';

import '../models/book_search_item.dart';
import '../models/book_work_details.dart';
import '../models/shelf_book.dart';
import '../services/open_library_service.dart';
import '../services/shelf_service.dart';
import '../widgets/book_cover_image.dart';
import '../widgets/save_book_sheet.dart';

/// Tela de ficha detalhada da obra obtida na Open Library.
class BookDetailsScreen extends StatefulWidget {
  const BookDetailsScreen({
    super.key,
    required this.book,
    required this.openLibraryService,
    required this.shelfService,
  });

  final BookSearchItem book;
  final OpenLibraryService openLibraryService;
  final ShelfService shelfService;

  @override
  State<BookDetailsScreen> createState() => _BookDetailsScreenState();
}

class _BookDetailsScreenState extends State<BookDetailsScreen> {
  late Future<BookWorkDetails> _detailsFuture;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _detailsFuture =
        widget.openLibraryService.fetchWorkDetails(widget.book.workKey);
  }

  void _reloadDetails() {
    setState(() {
      _detailsFuture =
          widget.openLibraryService.fetchWorkDetails(widget.book.workKey);
    });
  }

  Future<void> _handleSaveOrEdit(ShelfBook? existing) async {
    final formResult = await showSaveBookSheet(
      context,
      bookTitle: widget.book.title,
      bookAuthors: widget.book.authorsDisplay,
      initialNote: existing?.note ?? '',
      initialStatus: existing?.status ?? ReadingStatus.toRead,
      isEditing: existing != null,
    );

    if (formResult == null || !mounted) return;

    setState(() => _isSaving = true);
    try {
      if (existing == null) {
        await widget.shelfService.saveBook(
          book: widget.book,
          note: formResult.note,
          status: formResult.status,
        );
      } else {
        await widget.shelfService.updateBook(
          bookId: existing.id,
          note: formResult.note,
          status: formResult.status,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Livro salvo na sua estante pessoal!'
                : 'Indicação atualizada na estante!',
          ),
        ),
      );
    } on ShelfException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _handleToggleStatus(ShelfBook existing) async {
    try {
      await widget.shelfService.toggleStatus(existing);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Status alterado para "${existing.status.toggled.label}".',
          ),
        ),
      );
    } on ShelfException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ficha da Obra'),
      ),
      body: StreamBuilder<ShelfBook?>(
        stream: widget.shelfService.watchBookByWorkKey(widget.book.workKey),
        builder: (context, shelfSnapshot) {
          final savedBook = shelfSnapshot.data;

          return FutureBuilder<BookWorkDetails>(
            future: _detailsFuture,
            builder: (context, detailsSnapshot) {
              final details = detailsSnapshot.data;
              final effectiveCoverId = widget.book.coverId ?? details?.coverId;
              final coverUrl = effectiveCoverId != null && effectiveCoverId > 0
                  ? 'https://covers.openlibrary.org/b/id/$effectiveCoverId-L.jpg'
                  : null;
              final subjects = (details?.subjects.isNotEmpty ?? false)
                  ? details!.subjects
                  : widget.book.subjects;

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            BookCoverImage(
                              coverUrl: coverUrl,
                              title: widget.book.title,
                              width: 100,
                              height: 150,
                              borderRadius: 12,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.book.title,
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    widget.book.authorsDisplay,
                                    style: theme.textTheme.bodyLarge?.copyWith(
                                      color: colorScheme.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  _InfoLine(
                                    label: 'Publicação',
                                    value: widget.book.firstPublishYear
                                            ?.toString() ??
                                        'Não informada',
                                  ),
                                  if (widget.book.editionCount != null)
                                    _InfoLine(
                                      label: 'Edições',
                                      value: '${widget.book.editionCount}',
                                    ),
                                  if (widget.book.isbn != null)
                                    _InfoLine(
                                      label: 'ISBN',
                                      value: widget.book.isbn!,
                                    ),
                                  _InfoLine(
                                    label: 'Referência',
                                    value: widget.book.shortWorkId,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (savedBook != null) ...[
                      Card(
                        color: colorScheme.secondaryContainer.withValues(
                          alpha: 0.55,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.bookmark_rounded,
                                    color: colorScheme.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Livro salvo na sua estante',
                                    style:
                                        theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const Spacer(),
                                  Chip(
                                    label: Text(savedBook.status.label),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Por que merece entrar na roda de leitura:',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                savedBook.note,
                                style: theme.textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  FilledButton.icon(
                                    onPressed: _isSaving
                                        ? null
                                        : () => _handleSaveOrEdit(savedBook),
                                    icon: const Icon(Icons.edit_outlined),
                                    label: const Text('Editar nota/status'),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        _handleToggleStatus(savedBook),
                                    icon: const Icon(Icons.swap_horiz_rounded),
                                    label: Text(
                                      'Marcar como "${savedBook.status.toggled.label}"',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ] else ...[
                      FilledButton.icon(
                        onPressed:
                            _isSaving ? null : () => _handleSaveOrEdit(null),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        icon: const Icon(Icons.bookmark_add_outlined),
                        label: const Text('Salvar na estante pessoal'),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Text(
                      'Sinopse e ficha da obra',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (detailsSnapshot.connectionState ==
                        ConnectionState.waiting)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              ),
                              SizedBox(width: 12),
                              Text('Carregando detalhes completos da obra...'),
                            ],
                          ),
                        ),
                      )
                    else if (detailsSnapshot.hasError)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Não foi possível carregar a sinopse completa (${detailsSnapshot.error}).',
                                style: theme.textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 8),
                              TextButton.icon(
                                onPressed: _reloadDetails,
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Tentar novamente'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            details?.description ??
                                'Esta obra não possui sinopse cadastrada na Open Library, mas os dados bibliográficos acima já podem ser salvos na sua estante.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              height: 1.45,
                            ),
                          ),
                        ),
                      ),
                    if (subjects.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Text(
                        'Temas e assuntos',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: subjects
                            .map((subject) => Chip(label: Text(subject)))
                            .toList(),
                      ),
                    ],
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: RichText(
        text: TextSpan(
          style: theme.textTheme.bodySmall,
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }
}
