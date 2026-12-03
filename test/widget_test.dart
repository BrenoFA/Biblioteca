import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:proxima_pagina/main.dart';
import 'package:proxima_pagina/models/book_search_item.dart';
import 'package:proxima_pagina/models/book_work_details.dart';
import 'package:proxima_pagina/models/shelf_book.dart';
import 'package:proxima_pagina/screens/auth_screen.dart';
import 'package:proxima_pagina/screens/home_screen.dart';
import 'package:proxima_pagina/screens/search_books_screen.dart';
import 'package:proxima_pagina/services/auth_service.dart';
import 'package:proxima_pagina/services/open_library_service.dart';
import 'package:proxima_pagina/services/push_notification_service.dart';
import 'package:proxima_pagina/services/shelf_service.dart';
import 'package:proxima_pagina/widgets/save_book_sheet.dart';

class _FakePushNotificationService extends PushNotificationService {
  final String _fakeToken = 'abcdef1234567890_TOKEN_SECRETO_XYZ987';
  final AuthorizationStatus _fakeStatus = AuthorizationStatus.authorized;

  @override
  String? get token => _fakeToken;

  @override
  AuthorizationStatus get authorizationStatus => _fakeStatus;

  @override
  String get maskedToken {
    return '${_fakeToken.substring(0, 6)}••••••••••••${_fakeToken.substring(_fakeToken.length - 6)}';
  }

  @override
  String get statusLabel => switch (_fakeStatus) {
        AuthorizationStatus.authorized => 'Autorizada',
        AuthorizationStatus.provisional => 'Provisória',
        AuthorizationStatus.denied => 'Negada',
        AuthorizationStatus.deniedPermanently => 'Bloqueada permanentemente',
        AuthorizationStatus.notDetermined => 'Pendente',
      };

  @override
  Future<void> initialize() async {}

  @override
  Future<AuthorizationStatus> requestPermission() async => _fakeStatus;

  @override
  Future<String?> refreshToken() async => _fakeToken;
}

class _FakeAuthService extends AuthService {
  _FakeAuthService({this.fakePendingName});

  final String? fakePendingName;

  @override
  String? get pendingDisplayName => fakePendingName;
}

class _FakeShelfService extends ShelfService {
  @override
  Stream<List<ShelfBook>> watchUserShelf() => Stream.value(const []);

  @override
  Stream<ShelfBook?> watchBookByWorkKey(String workKey) => Stream.value(null);
}

void main() {
  group('Modelos da Open Library e Estante', () {
    test('BookSearchItem.fromSearchJson trata campos opcionais e inválidos', () {
      final item = BookSearchItem.fromSearchJson({
        'key': '/works/OL123W',
        'title': 'Dom Casmurro',
        'author_name': ['Machado de Assis'],
        'first_publish_year': 1899,
        'cover_i': -1,
        'edition_count': 113,
        'isbn': ['9788508040810'],
      });

      expect(item.workKey, '/works/OL123W');
      expect(item.shortWorkId, 'OL123W');
      expect(item.title, 'Dom Casmurro');
      expect(item.authorsDisplay, 'Machado de Assis');
      expect(item.coverId, isNull);
      expect(item.coverUrl(), isNull);
      expect(item.firstPublishYear, 1899);
      expect(item.isbn, '9788508040810');

      final withoutAuthor = BookSearchItem.fromSearchJson({
        'key': '/works/OL999W',
        'title': 'Obra Anônima',
      });
      expect(withoutAuthor.authorsDisplay, 'Autoria não informada');
    });

    test('BookWorkDetails.fromWorkJson aceita description em String e Map', () {
      final asString = BookWorkDetails.fromWorkJson({
        'key': '/works/OL1W',
        'title': 'Livro A',
        'description': 'Sinopse direta em texto.',
        'covers': [-1, 6498519],
        'subjects': ['Ficção', 'Ficção', 'Clássico'],
      });

      expect(asString.description, 'Sinopse direta em texto.');
      expect(asString.coverId, 6498519);
      expect(asString.subjects, ['Ficção', 'Clássico']);

      final asMap = BookWorkDetails.fromWorkJson({
        'key': '/works/OL2W',
        'title': 'Livro B',
        'description': {
          'type': '/type/text',
          'value': 'Sinopse dentro de objeto.',
        },
      });

      expect(asMap.description, 'Sinopse dentro de objeto.');
    });

    test('ShelfBook.fromMap e ReadingStatus funcionam corretamente', () {
      final book = ShelfBook.fromMap('OL45804W', {
        'uid': 'user-123',
        'workKey': '/works/OL45804W',
        'title': 'Fantastic Mr. Fox',
        'authors': ['Roald Dahl'],
        'note': 'Leitura divertida para discutir astúcia.',
        'status': 'Para ler',
      });

      expect(book.uid, 'user-123');
      expect(book.status, ReadingStatus.toRead);
      expect(book.status.toggled, ReadingStatus.read);
      expect(ShelfService.documentIdFromWorkKey('/works/OL45804W'), 'OL45804W');
    });
  });

  group('OpenLibraryService', () {
    test('searchBooks converte JSON em lista de BookSearchItem', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.path, '/search.json');
        expect(request.url.queryParameters['title'], 'Dom Casmurro');
        return http.Response(
          jsonEncode({
            'docs': [
              {
                'key': '/works/OL893415W',
                'title': 'Dom Casmurro',
                'author_name': ['Machado de Assis'],
                'first_publish_year': 1899,
                'cover_i': 647501,
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = OpenLibraryService(client: mockClient);
      final results = await service.searchBooks(
        'Dom Casmurro',
        filter: OpenLibrarySearchFilter.title,
      );

      expect(results, hasLength(1));
      expect(results.first.title, 'Dom Casmurro');
      expect(results.first.authorsDisplay, 'Machado de Assis');
      expect(
        results.first.coverUrl(size: 'M'),
        'https://covers.openlibrary.org/b/id/647501-M.jpg',
      );
    });

    test('searchBooks lança OpenLibraryException quando API retorna erro HTTP',
        () async {
      final mockClient = MockClient((_) async => http.Response('Erro', 503));
      final service = OpenLibraryService(client: mockClient);

      expect(
        () => service.searchBooks('Machado'),
        throwsA(isA<OpenLibraryException>()),
      );
    });
  });

  group('AuthService.mapErrorCode', () {
    test('traduz códigos comuns do Firebase Auth para português', () {
      expect(
        AuthService.mapErrorCode('email-already-in-use'),
        contains('já está cadastrado'),
      );
      expect(
        AuthService.mapErrorCode('weak-password'),
        contains('pelo menos 6 caracteres'),
      );
    });
  });

  group('Testes de Interface (Widgets)', () {
    testWidgets('Exibe aviso amigável quando Firebase não está configurado',
        (tester) async {
      await tester.pumpWidget(
        const ProximaPaginaApp(
          firebaseReady: false,
          setupMessage: 'Credenciais pendentes',
        ),
      );

      expect(find.text('Conecte seu projeto ao Firebase'), findsOneWidget);
      expect(find.text('Credenciais pendentes'), findsOneWidget);
    });

    testWidgets('AuthScreen valida campos obrigatórios de login e cadastro',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AuthScreen(authService: AuthService()),
        ),
      );

      await tester.tap(find.text('Entrar no clube'));
      await tester.pump();
      expect(find.text('Informe seu e-mail.'), findsOneWidget);
      expect(find.text('Informe sua senha.'), findsOneWidget);

      await tester.tap(find.text('Cadastrar'));
      await tester.pump();
      expect(find.text('Nome completo'), findsOneWidget);
      expect(find.text('Confirmar senha'), findsOneWidget);
    });

    testWidgets('SearchBooksScreen valida busca vazia e exibe resultados',
        (tester) async {
      final mockClient = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'docs': [
              {
                'key': '/works/OL100W',
                'title': 'Capitães da Areia',
                'author_name': ['Jorge Amado'],
                'first_publish_year': 1937,
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SearchBooksScreen(
              openLibraryService: OpenLibraryService(client: mockClient),
              shelfService: ShelfService(),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buscar'));
      await tester.pump();
      expect(
        find.text('Digite um título ou autor para pesquisar.'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byType(TextFormField),
        'Capitães da Areia',
      );
      await tester.tap(find.text('Buscar'));
      await tester.pumpAndSettle();

      expect(find.text('Capitães da Areia'), findsNWidgets(3));
      expect(find.text('Jorge Amado'), findsOneWidget);
      expect(find.text('Ano: 1937'), findsOneWidget);
    });

    testWidgets('SearchBooksScreen trata busca sem resultados e erro HTTP',
        (tester) async {
      var returnError = false;
      final mockClient = MockClient((_) async {
        if (returnError) {
          return http.Response('Erro interno', 500);
        }
        return http.Response(
          jsonEncode({'docs': []}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SearchBooksScreen(
              openLibraryService: OpenLibraryService(client: mockClient),
              shelfService: ShelfService(),
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextFormField), 'LivroInexistente123');
      await tester.tap(find.text('Buscar'));
      await tester.pumpAndSettle();

      expect(
        find.text('Nenhum resultado para "LivroInexistente123"'),
        findsOneWidget,
      );

      returnError = true;
      await tester.tap(find.text('Buscar'));
      await tester.pumpAndSettle();

      expect(find.text('Não foi possível buscar os livros'), findsOneWidget);
      expect(find.text('Tentar novamente'), findsOneWidget);
    });

    testWidgets('SaveBookSheet exige justificativa e pede confirmação',
        (tester) async {
      SaveBookFormResult? savedResult;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  savedResult = await showSaveBookSheet(
                    context,
                    bookTitle: '1984',
                    bookAuthors: 'George Orwell',
                  );
                },
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Salvar na estante'));
      await tester.pump();
      expect(
        find.text('Escreva uma nota explicando sua indicação.'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byType(TextFormField),
        'Distopia essencial para debate sobre vigilância.',
      );
      await tester.tap(find.text('Lido'));
      await tester.pump();

      await tester.tap(find.text('Salvar na estante'));
      await tester.pumpAndSettle();
      expect(find.text('Salvar na estante?'), findsOneWidget);

      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();

      expect(savedResult, isNotNull);
      expect(savedResult!.status, ReadingStatus.read);
      expect(
        savedResult!.note,
        'Distopia essencial para debate sobre vigilância.',
      );
    });
  });

  group('Desafio FCM (Push Notifications)', () {
    test('PushNotificationService mascara token e define texto sugerido', () {
      final push = _FakePushNotificationService();
      expect(push.statusLabel, 'Autorizada');
      expect(push.maskedToken, 'abcdef••••••••••••XYZ987');
      expect(push.maskedToken, isNot(contains('TOKEN_SECRETO')));
      expect(
        PushNotificationService.suggestedTestBody,
        'Próxima Página: escolha um livro para o próximo encontro.',
      );
    });

    testWidgets(
        'HomeScreen exibe diálogo FCM com token mascarado, SnackBar em primeiro plano e abre estante ao tocar no aviso',
        (tester) async {
      final fakePush = _FakePushNotificationService();
      final mockClient = MockClient(
        (_) async => http.Response(jsonEncode({'docs': []}), 200),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            userLabel: 'leitor@teste.com',
            authService: AuthService(),
            openLibraryService: OpenLibraryService(client: mockClient),
            shelfService: _FakeShelfService(),
            pushNotificationService: fakePush,
          ),
        ),
      );

      // 1. Diálogo de configuração/teste FCM pelo ícone de sino
      await tester.tap(find.byTooltip('Notificações Push (FCM)'));
      await tester.pumpAndSettle();

      expect(find.text('Notificações Push (FCM)'), findsOneWidget);
      expect(find.text('Permissão: Autorizada'), findsOneWidget);
      expect(
        find.text('Token do dispositivo: abcdef••••••••••••XYZ987'),
        findsOneWidget,
      );
      expect(
        find.text(PushNotificationService.suggestedTestBody),
        findsOneWidget,
      );

      await tester.tap(find.text('Fechar'));
      await tester.pumpAndSettle();

      // 2. Recebimento em primeiro plano (SnackBar)
      fakePush.emitTestNotification(
        const PushNotificationPayload(
          title: 'Próxima Página',
          body: PushNotificationService.suggestedTestBody,
          openedFromTap: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Próxima Página: ${PushNotificationService.suggestedTestBody}',
        ),
        findsOneWidget,
      );
      expect(find.text('Estante'), findsOneWidget);

      // 3. Abertura ao tocar no aviso (troca para aba Minha Estante e abre diálogo)
      fakePush.emitTestNotification(
        const PushNotificationPayload(
          title: 'Próxima Página',
          body: PushNotificationService.suggestedTestBody,
          openedFromTap: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ver minha estante'), findsOneWidget);
      expect(
        find.text(PushNotificationService.suggestedTestBody),
        findsOneWidget,
      );

      await tester.tap(find.text('Ver minha estante'));
      await tester.pumpAndSettle();

      expect(find.text('Sua estante pessoal está vazia'), findsOneWidget);
    });

    testWidgets(
        'HomeScreen exibe o nome informado no cadastro logo no primeiro acesso',
        (tester) async {
      final mockClient = MockClient(
        (_) async => http.Response(jsonEncode({'docs': []}), 200),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            userLabel: 'novo@teste.com',
            authService: _FakeAuthService(fakePendingName: 'Breno Ferreira'),
            openLibraryService: OpenLibraryService(client: mockClient),
            shelfService: _FakeShelfService(),
          ),
        ),
      );

      expect(find.text('Olá, Breno Ferreira'), findsOneWidget);
      expect(find.text('Olá, novo@teste.com'), findsNothing);
    });
  });
}
