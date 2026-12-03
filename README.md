# Próxima Página — Clube de Leitura (Opção B)

Aplicativo desenvolvido em **Flutter + Dart** para a atividade final de **Programação Mobile I** (IFRO — Campus Ariquemes).

O **Próxima Página** permite pesquisar livros reais na API pública da **Open Library**, consultar a ficha detalhada de cada obra, autenticar leitores com **Firebase Authentication**, manter uma estante pessoal na nuvem com **Cloud Firestore** (isolada por `UID`) e receber notificações push com **Firebase Cloud Messaging (FCM)**.

---

## Vídeo de Demonstração

Assista à apresentação e explicação do código e do aplicativo em funcionamento:

- [Assistir ao vídeo no YouTube](https://youtu.be/2B0BWUoyR_w)

---

## Funcionalidades

- **Autenticação (`Firebase Auth`)**: cadastro com nome, e-mail e senha, login, logout com confirmação e proteção da estante pessoal apenas para usuários autenticados.
- **Busca na Open Library (`HTTP GET` + JSON)**: pesquisa por termo geral, título ou autor, com tratamento de carregamento, busca sem resultados e erros de conexão/resposta.
- **Ficha da Obra**: exibe capa, título, autoria, ano de publicação, edições, ISBN, sinopse e assuntos/temas vindos da API `/works/{id}.json`.
- **Estante Pessoal (`Cloud Firestore`)**: salva livros vinculados ao `UID` do usuário com justificativa (*por que merece entrar na roda de leitura*) e status (`Para ler` / `Lido`), permitindo listar, filtrar, editar, alternar status e excluir com confirmação.
- **Notificações Push (`FCM`)**: solicita permissão, disponibiliza cópia segura do token FCM no app, exibe notificações recebidas em primeiro plano e abre a estante ao tocar no aviso em segundo plano/encerrado.

---

## Tecnologias Utilizadas

- **Flutter** `3.47.7` & **Dart** `3.13.5`
- **http** (`^1.6.0`) — consumo da API pública da [Open Library](https://openlibrary.org/developers/api)
- **firebase_core** (`^5.2.0`)
- **firebase_auth** (`^7.1.0`)
- **cloud_firestore** (`^7.2.0`)
- **firebase_messaging** (`^17.1.0`)

---

## Estrutura Principal

```text
lib/
├── main.dart                         # Inicialização do Firebase, tema e AuthGate
├── firebase_options.dart             # Credenciais Firebase (gerado pelo flutterfire configure)
├── models/
│   ├── book_search_item.dart         # Modelo da busca na Open Library
│   ├── book_work_details.dart        # Modelo detalhado da obra (/works/*.json)
│   └── shelf_book.dart               # Modelo dos livros salvos no Firestore
├── services/
│   ├── open_library_service.dart     # Requisições HTTP GET e tratamento de erros
│   ├── auth_service.dart             # Login, cadastro, logout e mensagens de erro
│   ├── shelf_service.dart            # CRUD no Cloud Firestore por UID
│   └── push_notification_service.dart# Permissão, token e listeners FCM
├── screens/
│   ├── auth_screen.dart              # Tela de login e cadastro
│   ├── home_screen.dart              # Navegação principal, FCM e saída
│   ├── search_books_screen.dart      # Pesquisa de livros na Open Library
│   ├── book_details_screen.dart      # Ficha completa da obra
│   └── personal_shelf_screen.dart    # Estante pessoal com filtros e ações
└── widgets/
    ├── book_cover_image.dart         # Exibição da capa com fallback
    └── save_book_sheet.dart          # Formulário validado para salvar/editar
firestore.rules                       # Regras de segurança por UID do Cloud Firestore
DOCUMENTACAO.md                       # Explicação completa do código e roteiro do vídeo
```

---

## Como Configurar e Executar

### 1. Instalar dependências

```bash
flutter pub get
```

### 2. Conectar ao seu projeto Firebase

1. No [Firebase Console](https://console.firebase.google.com/), crie um projeto e ative:
   - **Authentication** → Provedor **E-mail/senha**
   - **Cloud Firestore** → Crie o banco e cole as regras de `firestore.rules`
   - **Cloud Messaging** → Habilitado por padrão no projeto Firebase
2. Instale/execute a CLI do FlutterFire na raiz do projeto para gerar `lib/firebase_options.dart` e `android/app/google-services.json`:

```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

### 3. Executar o aplicativo

- Em um dispositivo/emulador **Android com Google Play Services** (recomendado para testar o push FCM):

```bash
flutter run
```

- Ou para testar rapidamente a interface e a busca no navegador:

```bash
flutter run -d chrome
```

### 4. Executar análise e testes automatizados

```bash
flutter analyze
flutter test
```
