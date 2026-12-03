import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'services/auth_service.dart';
import 'services/open_library_service.dart';
import 'services/push_notification_service.dart';
import 'services/shelf_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final configStatus = await _tryInitializeFirebase();

  runApp(
    ProximaPaginaApp(
      firebaseReady: configStatus.isReady,
      setupMessage: configStatus.errorMessage,
    ),
  );
}

class _FirebaseInitResult {
  const _FirebaseInitResult({
    required this.isReady,
    this.errorMessage,
  });

  final bool isReady;
  final String? errorMessage;
}

Future<_FirebaseInitResult> _tryInitializeFirebase() async {
  try {
    final options = DefaultFirebaseOptions.currentPlatform;
    if (options.apiKey.startsWith('COLOQUE_') ||
        options.projectId.startsWith('COLOQUE_')) {
      return const _FirebaseInitResult(
        isReady: false,
        errorMessage:
            'As credenciais do Firebase ainda estão com valores de exemplo em lib/firebase_options.dart.',
      );
    }

    await Firebase.initializeApp(options: options);
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    return const _FirebaseInitResult(isReady: true);
  } on UnsupportedError catch (e) {
    return _FirebaseInitResult(
      isReady: false,
      errorMessage: e.message,
    );
  } catch (e) {
    return _FirebaseInitResult(
      isReady: false,
      errorMessage: 'Não foi possível inicializar o Firebase: $e',
    );
  }
}

/// Aplicação principal do clube de leitura Próxima Página.
class ProximaPaginaApp extends StatelessWidget {
  const ProximaPaginaApp({
    super.key,
    required this.firebaseReady,
    this.setupMessage,
  });

  final bool firebaseReady;
  final String? setupMessage;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF6B2D3E),
      brightness: Brightness.light,
    );

    return MaterialApp(
      title: 'Próxima Página',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: const Color(0xFFFAF6F0),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      home: firebaseReady
          ? const _AuthGate()
          : _FirebaseSetupNoticeScreen(details: setupMessage),
    );
  }
}

/// Protege a estante pessoal garantindo acesso apenas para usuários autenticados.
class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  late final AuthService _authService;
  late final OpenLibraryService _openLibraryService;
  late final ShelfService _shelfService;
  late final PushNotificationService _pushNotificationService;

  @override
  void initState() {
    super.initState();
    _authService = AuthService();
    _openLibraryService = OpenLibraryService();
    _shelfService = ShelfService();
    _pushNotificationService = PushNotificationService();
  }

  @override
  void dispose() {
    _pushNotificationService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authService.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        final user = snapshot.data;
        if (user == null) {
          return AuthScreen(authService: _authService);
        }

        return HomeScreen(
          user: user,
          authService: _authService,
          openLibraryService: _openLibraryService,
          shelfService: _shelfService,
          pushNotificationService: _pushNotificationService,
        );
      },
    );
  }
}

/// Tela informativa exibida caso o projeto ainda não tenha sido conectado ao Firebase.
class _FirebaseSetupNoticeScreen extends StatelessWidget {
  const _FirebaseSetupNoticeScreen({this.details});

  final String? details;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Próxima Página')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.settings_suggest_rounded,
                          color: theme.colorScheme.primary,
                          size: 32,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Conecte seu projeto ao Firebase',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (details != null) ...[
                      Text(
                        details!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    const Text(
                      'Para habilitar Login (Auth), Estante na Nuvem (Firestore) e Push (FCM):\n\n'
                      '1. Crie um projeto no Firebase Console e ative Authentication (E-mail/Senha), Cloud Firestore e Cloud Messaging.\n'
                      '2. Na pasta do projeto, execute:\n'
                      '   flutterfire configure\n'
                      '3. Publique as regras do arquivo firestore.rules no console do Firestore.\n'
                      '4. Execute o app novamente em Android ou Web.',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
