import 'package:flutter/material.dart';

import '../models/shelf_book.dart';
import '../services/open_library_service.dart';
import '../services/shelf_service.dart';
import '../widgets/book_cover_image.dart';
import '../widgets/save_book_sheet.dart';
import 'book_details_screen.dart';

enum _ShelfFilter {
  all('Todos'),
  toRead('Para ler'),
  read('Lido');

  const _ShelfFilter(this.label);
  final String label;
}

/// Tela da estante pessoal sincronizada no Cloud Firestore por UID.
class PersonalShelfScreen extends StatefulWidget {
  const PersonalShelfScreen({
    super.key,
    required this.shelfService,
    required this.openLibraryService,
    required this.onExploreTap,
  });

  final ShelfService shelfService;
  final OpenLibraryService openLibraryService;
  final VoidCallback onExploreTap;

  @override
  State<PersonalShelfScreen> createState() => _PersonalShelfScreenState();
}

class _PersonalShelfScreenState extends State<PersonalShelfScreen> {
  _ShelfFilter _filter = _ShelfFilter.all;

  Future<void> _editBook(ShelfBook book) async {
    final result = await showSaveBookSheet(
      context,
      bookTitle: book.title,
      bookAuthors: book.authorsDisplay,
      initialNote: book.note,
      initialStatus: book.status,
      isEditing: true,
    );

    if (result == null || !mounted) return;

    try {
      await widget.shelfService.updateBook(
        bookId: book.id,
        note: result.note,
        status: result.status,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Livro atualizado na estante!')),
      );
    } on ShelfException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _toggleStatus(ShelfBook book) async {
    try {
      await widget.shelfService.toggleStatus(book);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Status de "${book.title}" alterado para "${book.status.toggled.label}".',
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

  Future<void> _confirmDelete(ShelfBook book) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.delete_outline_rounded),
        title: const Text('Remover da estante?'),
        content: Text(
          'Tem certeza que deseja excluir "${book.title}" da sua estante pessoal?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await widget.shelfService.deleteBook(book.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"${book.title}" foi removido da estante.')),
      );
    } on ShelfException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  void _openDetails(ShelfBook book) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BookDetailsScreen(
          book: book.toSearchItem(),
          openLibraryService: widget.openLibraryService,
          shelfService: widget.shelfService,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return StreamBuilder<List<ShelfBook>>(
      stream: widget.shelfService.watchUserShelf(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text('Carregando sua estante na nuvem...'),
              ],
            ),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 52,
                    color: colorScheme.error,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Erro ao carregar a estante',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    snapshot.error.toString(),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        final allBooks = snapshot.data ?? const <ShelfBook>[];
        if (allBooks.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.bookmarks_outlined,
                    size: 60,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Sua estante pessoal está vazia',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pesquise livros na Open Library, registre por que eles merecem entrar na roda de leitura e acompanhe o status.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: widget.onExploreTap,
                    icon: const Icon(Icons.search_rounded),
                    label: const Text('Explorar livros'),
                  ),
                ],
              ),
            ),
          );
        }

        final toReadCount =
            allBooks.where((b) => b.status == ReadingStatus.toRead).length;
        final readCount =
            allBooks.where((b) => b.status == ReadingStatus.read).length;

        final filteredBooks = switch (_filter) {
          _ShelfFilter.all => allBooks,
          _ShelfFilter.toRead =>
            allBooks.where((b) => b.status == ReadingStatus.toRead).toList(),
          _ShelfFilter.read =>
            allBooks.where((b) => b.status == ReadingStatus.read).toList(),
        };

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _SummaryBadge(
                        label: 'Total',
                        value: '${allBooks.length}',
                      ),
                      const SizedBox(width: 8),
                      _SummaryBadge(
                        label: 'Para ler',
                        value: '$toReadCount',
                      ),
                      const SizedBox(width: 8),
                      _SummaryBadge(
                        label: 'Lidos',
                        value: '$readCount',
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: _ShelfFilter.values.map((option) {
                      return ChoiceChip(
                        label: Text(option.label),
                        selected: _filter == option,
                        onSelected: (_) => setState(() => _filter = option),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: filteredBooks.isEmpty
                  ? Center(
                      child: Text(
                        'Nenhum livro com o status "${_filter.label}".',
                        style: theme.textTheme.bodyLarge,
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      itemCount: filteredBooks.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final book = filteredBooks[index];
                        final isRead = book.status == ReadingStatus.read;

                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    BookCoverImage(
                                      coverUrl: book.coverUrl(size: 'M'),
                                      title: book.title,
                                      width: 56,
                                      height: 84,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            book.title,
                                            style: theme.textTheme.titleMedium
                                                ?.copyWith(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            book.authorsDisplay,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color:
                                                  colorScheme.onSurfaceVariant,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isRead
                                                  ? Colors.green.withValues(
                                                      alpha: 0.14,
                                                    )
                                                  : Colors.amber.withValues(
                                                      alpha: 0.18,
                                                    ),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  isRead
                                                      ? Icons
                                                          .check_circle_rounded
                                                      : Icons.schedule_rounded,
                                                  size: 14,
                                                  color: isRead
                                                      ? Colors.green.shade800
                                                      : Colors.orange.shade900,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  book.status.label,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: isRead
                                                        ? Colors.green.shade900
                                                        : Colors
                                                            .orange.shade900,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: colorScheme.surfaceContainerLow,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Por que merece entrar na roda:',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        book.note,
                                        style: theme.textTheme.bodyMedium,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () => _openDetails(book),
                                      icon: const Icon(
                                        Icons.menu_book_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Ficha'),
                                    ),
                                    TextButton.icon(
                                      onPressed: () => _toggleStatus(book),
                                      icon: const Icon(
                                        Icons.swap_horiz_rounded,
                                        size: 18,
                                      ),
                                      label: Text(
                                        'Marcar "${book.status.toggled.label}"',
                                      ),
                                    ),
                                    TextButton.icon(
                                      onPressed: () => _editBook(book),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Editar'),
                                    ),
                                    TextButton.icon(
                                      onPressed: () => _confirmDelete(book),
                                      style: TextButton.styleFrom(
                                        foregroundColor: colorScheme.error,
                                      ),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Excluir'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _SummaryBadge extends StatelessWidget {
  const _SummaryBadge({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
