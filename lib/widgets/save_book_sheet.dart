import 'package:flutter/material.dart';

import '../models/shelf_book.dart';

/// Dados validados e confirmados pelo usuário ao salvar ou editar um livro.
class SaveBookFormResult {
  const SaveBookFormResult({
    required this.note,
    required this.status,
  });

  final String note;
  final ReadingStatus status;
}

/// Abre o formulário modal para registrar a justificativa literária e o status.
Future<SaveBookFormResult?> showSaveBookSheet(
  BuildContext context, {
  required String bookTitle,
  required String bookAuthors,
  String initialNote = '',
  ReadingStatus initialStatus = ReadingStatus.toRead,
  bool isEditing = false,
}) {
  return showModalBottomSheet<SaveBookFormResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => _SaveBookSheetContent(
      bookTitle: bookTitle,
      bookAuthors: bookAuthors,
      initialNote: initialNote,
      initialStatus: initialStatus,
      isEditing: isEditing,
    ),
  );
}

class _SaveBookSheetContent extends StatefulWidget {
  const _SaveBookSheetContent({
    required this.bookTitle,
    required this.bookAuthors,
    required this.initialNote,
    required this.initialStatus,
    required this.isEditing,
  });

  final String bookTitle;
  final String bookAuthors;
  final String initialNote;
  final ReadingStatus initialStatus;
  final bool isEditing;

  @override
  State<_SaveBookSheetContent> createState() => _SaveBookSheetContentState();
}

class _SaveBookSheetContentState extends State<_SaveBookSheetContent> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _noteController;
  late ReadingStatus _selectedStatus;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController(text: widget.initialNote);
    _selectedStatus = widget.initialStatus;
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _confirmAndSubmit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.bookmark_added_outlined),
        title: Text(
          widget.isEditing ? 'Confirmar alterações?' : 'Salvar na estante?',
        ),
        content: Text(
          'Livro: ${widget.bookTitle}\n'
          'Status: ${_selectedStatus.label}\n\n'
          'Deseja ${widget.isEditing ? 'atualizar este registro' : 'adicionar este livro à sua estante pessoal'}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Revisar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      Navigator.of(context).pop(
        SaveBookFormResult(
          note: _noteController.text.trim(),
          status: _selectedStatus,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets;
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + viewInsets.bottom),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.isEditing
                    ? 'Editar indicação do clube'
                    : 'Adicionar à estante pessoal',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${widget.bookTitle} • ${widget.bookAuthors}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Status de leitura',
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              SegmentedButton<ReadingStatus>(
                segments: const [
                  ButtonSegment(
                    value: ReadingStatus.toRead,
                    label: Text('Para ler'),
                    icon: Icon(Icons.schedule_rounded),
                  ),
                  ButtonSegment(
                    value: ReadingStatus.read,
                    label: Text('Lido'),
                    icon: Icon(Icons.check_circle_outline_rounded),
                  ),
                ],
                selected: {_selectedStatus},
                onSelectionChanged: (selection) {
                  setState(() {
                    _selectedStatus = selection.first;
                  });
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _noteController,
                maxLines: 4,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText:
                      'Por que este livro merece entrar na roda de leitura?',
                  hintText:
                      'Ex.: Ótima narrativa para debater memória e ponto de vista no próximo encontro.',
                  alignLabelWithHint: true,
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) {
                    return 'Escreva uma nota explicando sua indicação.';
                  }
                  if (text.length < 5) {
                    return 'Escreva pelo menos 5 caracteres na justificativa.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _confirmAndSubmit,
                    icon: const Icon(Icons.save_rounded),
                    label: Text(
                      widget.isEditing ? 'Salvar alterações' : 'Salvar na estante',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
