import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import '../services/open_library_service.dart';
import '../services/push_notification_service.dart';
import '../services/shelf_service.dart';
import 'personal_shelf_screen.dart';
import 'search_books_screen.dart';

/// Tela principal autenticada com navegação entre Busca e Estante Pessoal.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.user,
    this.userLabel,
    required this.authService,
    required this.openLibraryService,
    required this.shelfService,
    this.pushNotificationService,
  }) : assert(user != null || userLabel != null);

  final User? user;
  final String? userLabel;
  final AuthService authService;
  final OpenLibraryService openLibraryService;
  final ShelfService shelfService;
  final PushNotificationService? pushNotificationService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  StreamSubscription<PushNotificationPayload>? _notificationSub;

  @override
  void initState() {
    super.initState();
    _setupPushNotifications();
  }

  Future<void> _setupPushNotifications() async {
    final pushService = widget.pushNotificationService;
    if (pushService == null) return;

    _notificationSub = pushService.notifications.listen(_onPushReceived);
    await pushService.initialize();
  }

  void _onPushReceived(PushNotificationPayload payload) {
    if (!mounted) return;

    if (payload.openedFromTap) {
      setState(() => _currentIndex = 1);
      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.notifications_active_rounded),
          title: Text(payload.title),
          content: Text(payload.body),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Ver minha estante'),
            ),
          ],
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: Text('${payload.title}: ${payload.body}'),
        action: SnackBarAction(
          label: 'Estante',
          onPressed: () {
            if (mounted) setState(() => _currentIndex = 1);
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _notificationSub?.cancel();
    super.dispose();
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.logout_rounded),
        title: const Text('Sair da conta?'),
        content: Text(
          'Você está conectado como ${widget.user?.email ?? widget.userLabel ?? 'leitor'}. '
          'Seus livros permanecem salvos na nuvem ao entrar novamente.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Sair'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await widget.authService.signOut();
    }
  }

  Future<void> _openPushDialog() async {
    final pushService = widget.pushNotificationService;
    if (pushService == null) return;

    await pushService.refreshToken();
    if (!mounted) return;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final hasToken =
              pushService.token != null && pushService.token!.isNotEmpty;

          return AlertDialog(
            icon: const Icon(Icons.notifications_outlined),
            title: const Text('Notificações Push (FCM)'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Permissão: ${pushService.statusLabel}'),
                  const SizedBox(height: 8),
                  Text('Token do dispositivo: ${pushService.maskedToken}'),
                  const SizedBox(height: 12),
                  const Text(
                    'Mensagem sugerida no Firebase Console:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  const SelectableText(
                    PushNotificationService.suggestedTestBody,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  await pushService.requestPermission();
                  await pushService.refreshToken();
                  setDialogState(() {});
                },
                child: const Text('Atualizar'),
              ),
              if (hasToken)
                FilledButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: pushService.token!),
                    );
                    if (!dialogContext.mounted) return;
                    Navigator.of(dialogContext).pop();
                    if (!mounted) return;
                    ScaffoldMessenger.of(this.context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Token FCM copiado! Cole no envio de teste do Firebase Console.',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Copiar token'),
                ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Fechar'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayName = widget.user?.displayName?.trim();
    final pendingName = widget.authService.pendingDisplayName?.trim();
    final greeting = (displayName != null && displayName.isNotEmpty)
        ? displayName
        : (pendingName != null && pendingName.isNotEmpty)
            ? pendingName
            : (widget.user?.email ?? widget.userLabel ?? 'Leitor');

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Próxima Página',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              'Olá, $greeting',
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ],
        ),
        actions: [
          if (widget.pushNotificationService != null)
            IconButton(
              tooltip: 'Notificações Push (FCM)',
              onPressed: _openPushDialog,
              icon: const Icon(Icons.notifications_outlined),
            ),
          IconButton(
            tooltip: 'Sair da conta',
            onPressed: _confirmSignOut,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          SearchBooksScreen(
            openLibraryService: widget.openLibraryService,
            shelfService: widget.shelfService,
          ),
          PersonalShelfScreen(
            shelfService: widget.shelfService,
            openLibraryService: widget.openLibraryService,
            onExploreTap: () => setState(() => _currentIndex = 0),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.search_rounded),
            selectedIcon: Icon(Icons.search_rounded),
            label: 'Explorar',
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmarks_outlined),
            selectedIcon: Icon(Icons.bookmarks_rounded),
            label: 'Minha Estante',
          ),
        ],
      ),
    );
  }
}
