# Documentação Completa — Próxima Página

Este guia explica em detalhes como o projeto **Próxima Página (Opção B — Curadoria Literária)** foi construído, como cada arquivo funciona e o que você precisa configurar e mostrar no vídeo de apresentação (4 a 7 minutos).

---

## 1. Visão Geral da Arquitetura

O aplicativo foi organizado em **4 camadas** dentro de `lib/`:

1. **`models/`** — Estruturas de dados em Dart e conversão de JSON / Firestore:
   - `book_search_item.dart`: representa um resultado retornado pela busca da Open Library.
   - `book_work_details.dart`: representa a ficha detalhada de uma obra (`/works/{id}.json`).
   - `shelf_book.dart`: representa um livro salvo na estante do usuário no Cloud Firestore (`Para ler` ou `Lido`).
2. **`services/`** — Comunicação externa (API HTTP e Firebase):
   - `open_library_service.dart`: faz requisições `HTTP GET` na Open Library e trata erros de rede/timeout/status.
   - `auth_service.dart`: gerencia cadastro, entrada, saída e mensagens de erro legíveis no `FirebaseAuth`.
   - `shelf_service.dart`: faz salvar, listar em tempo real, editar, alternar status e excluir no `Cloud Firestore`, sempre vinculado ao `UID`.
   - `push_notification_service.dart`: integra o `FirebaseMessaging` (permissão, token de teste e listeners de notificação).
3. **`screens/`** — Telas principais do aplicativo:
   - `auth_screen.dart`: formulário único alternável entre **Entrar** e **Cadastrar**.
   - `home_screen.dart`: barra superior, diálogo de token FCM, confirmação de logout e `NavigationBar` entre **Explorar** e **Minha Estante**.
   - `search_books_screen.dart`: campo de busca validado, filtros (`Tudo`, `Título`, `Autor`), sugestões rápidas e lista de livros.
   - `book_details_screen.dart`: ficha completa da obra + botão/cartão para salvar ou editar na estante.
   - `personal_shelf_screen.dart`: lista em tempo real da estante do usuário com contadores, filtros por status, edição, alternância de status e exclusão confirmada.
4. **`widgets/`** — Componentes visuais reutilizáveis:
   - `book_cover_image.dart`: carrega a capa pela Covers API da Open Library com placeholder elegante caso não exista capa.
   - `save_book_sheet.dart`: formulário modal com validação da justificativa (*"Por que este livro merece entrar na roda de leitura?"*), seleção de status e diálogo de confirmação antes de gravar.

---

## 2. Como o JSON da Open Library vira dados do app (Explicação para o vídeo)

O professor pede explicitamente no vídeo: **"Explique como o JSON vira dados do app"**. Veja exatamente como isso acontece no código:

### Passo 1: Requisição HTTP GET (`lib/services/open_library_service.dart`)
Quando o usuário digita um termo e toca em **Buscar**, o método `searchBooks()` monta uma URL HTTPS para `https://openlibrary.org/search.json` passando:
- `q`, `title` ou `author` (conforme o filtro escolhido na tela);
- `fields=key,title,author_name,first_publish_year,cover_i,edition_count,isbn,subject` para trazer apenas os campos necessários e deixar a resposta leve;
- `limit=25`.

Em seguida, `_getJson(uri)` executa `_client.get(uri, headers: _headers).timeout(_timeout)`:
- Se o status HTTP for diferente de `200`, lança `OpenLibraryException` com mensagem amigável.
- Se houver falha de conexão, timeout ou JSON malformado, também captura e converte em `OpenLibraryException`, permitindo que a tela mostre um estado de erro com botão **"Tentar novamente"**.
- Quando dá `200`, `jsonDecode(utf8.decode(response.bodyBytes))` transforma o texto JSON em `Map<String, dynamic>`.

### Passo 2: Conversão do array `docs` (`lib/models/book_search_item.dart`)
A Open Library devolve uma lista dentro da chave `docs`. Cada elemento do `docs` passa por:

```dart
BookSearchItem.fromSearchJson(Map<String, dynamic> json)
```

Esse factory lê com segurança:
- `json['key']` → `workKey` (ex.: `"/works/OL893415W"`);
- `json['title']` → `title` (com fallback `"Título não informado"`);
- `json['author_name']` → lista de strings convertida para `List<String>` (se vier ausente, `authorsDisplay` exibe `"Autoria não informada"`);
- `json['cover_i']` → `coverId` (só é aceito se for `int > 0`, pois a API às vezes retorna `-1`);
- `json['first_publish_year']`, `json['edition_count']`, `json['isbn']` e `json['subject']`.

Com `coverId`, o método `coverUrl(size: 'M')` monta o endereço da capa:
`https://covers.openlibrary.org/b/id/{coverId}-M.jpg`.

### Passo 3: Ficha detalhada da obra (`lib/models/book_work_details.dart`)
Ao tocar em um livro da lista, abre a `BookDetailsScreen`, que chama:

```dart
openLibraryService.fetchWorkDetails(book.workKey)
```

Isso faz um segundo `HTTP GET` em `https://openlibrary.org/works/{id}.json` e converte via `BookWorkDetails.fromWorkJson(json)`.
Um detalhe importante da Open Library tratado nesse arquivo é que o campo `description` (sinopse) às vezes vem como texto simples (`String`) e às vezes vem como objeto (`{"type": "/type/text", "value": "..."}`). O `fromWorkJson` trata os dois formatos automaticamente.

---

## 3. Autenticação e Proteção da Estante (`lib/main.dart` e `lib/services/auth_service.dart`)

No `lib/main.dart`, o widget `_AuthGate` usa um `StreamBuilder<User?>` ligado ao `FirebaseAuth.instance.authStateChanges()`:

- Se `snapshot.data == null` (usuário não logado), o aplicativo exibe somente a `AuthScreen` (Entrar / Cadastrar).
- Se `snapshot.data != null` (usuário autenticado), o aplicativo libera a `HomeScreen` com as abas **Explorar** e **Minha Estante**.

No `AuthService`:
- `register()` cria a conta com `createUserWithEmailAndPassword` e salva o nome do leitor com `updateDisplayName`.
- `signIn()` autentica com `signInWithEmailAndPassword`.
- `signOut()` encerra a sessão (após confirmação em diálogo na `HomeScreen`).
- `mapErrorCode()` traduz códigos técnicos como `invalid-credential`, `email-already-in-use`, `weak-password` e `network-request-failed` para mensagens claras em português.

Além da camada visual (`_AuthGate`), o `ShelfService` também verifica `_auth.currentUser?.uid` antes de qualquer leitura ou escrita no Firestore.

---

## 4. Cloud Firestore, Persistência e Regras por UID (`firestore.rules`)

### Onde os dados são salvos
No `lib/services/shelf_service.dart`, cada livro salvo vai para o caminho:

```text
users/{uid}/books/{workId}
```

Por exemplo, se o usuário tem `uid = "abc123"` e salvou `Dom Casmurro` (`/works/OL893415W`), o documento fica em `users/abc123/books/OL893415W`.
Usar o identificador da obra como ID do documento evita salvar o mesmo livro duplicado na estante do usuário.

Cada documento grava os seguintes campos:
- `uid`: UID do usuário autenticado;
- `workKey`: referência da obra na Open Library (ex.: `"/works/OL893415W"`);
- `title`: título da obra;
- `authors`: lista de autores;
- `coverId` e `firstPublishYear`: metadados para exibir capa e ano na estante;
- `note`: justificativa de por que o livro merece entrar na roda de leitura;
- `status`: `"Para ler"` ou `"Lido"`;
- `createdAt` e `updatedAt`: carimbos de data/hora do servidor (`FieldValue.serverTimestamp()`).

### Como a estante persiste após fechar e abrir o app
Como os dados ficam armazenados no Cloud Firestore vinculados ao `UID` do usuário, ao fechar o app e reabrir (ou fazer logout e login novamente na mesma conta), o `StreamBuilder` de `watchUserShelf()` busca automaticamente a coleção do usuário na nuvem e exibe tudo intacto.

### Como o `firestore.rules` protege os dados (Explicação para o vídeo)

```javascript
match /users/{userId}/books/{bookId} {
  allow read, delete: if request.auth != null && request.auth.uid == userId;

  allow create, update: if request.auth != null
    && request.auth.uid == userId
    && request.resource.data.uid == request.auth.uid
    && request.resource.data.workKey is string
    && request.resource.data.workKey.size() > 0
    && request.resource.data.title is string
    && request.resource.data.title.size() > 0
    && request.resource.data.note is string
    && request.resource.data.note.size() > 0
    && request.resource.data.status in ['Para ler', 'Lido'];
}
```

Pontos principais para explicar ao professor:
1. `request.auth != null` impede qualquer acesso anônimo.
2. `request.auth.uid == userId` garante no servidor do Firebase que cada conta só lê, cria, edita e exclui documentos dentro do caminho do seu próprio `UID`.
3. `request.resource.data.uid == request.auth.uid` garante que o campo `uid` gravado dentro do documento também pertença ao usuário autenticado.
4. Também valida que `title`, `workKey` e `note` não estão vazios e que `status` só aceita `'Para ler'` ou `'Lido'`.

---

## 5. Notificações Push com Firebase Cloud Messaging (FCM)

O arquivo `lib/services/push_notification_service.dart` concentra toda a integração:

- **Permissão**: `requestPermission()` solicita autorização de notificações ao sistema operacional (no `AndroidManifest.xml`, já incluímos `android.permission.POST_NOTIFICATIONS` para Android 13+).
- **Token do dispositivo**: `refreshToken()` chama `_messaging.getToken()`. Na barra superior da `HomeScreen`, o ícone de **sino** abre um modal com:
  - o status da permissão (`Autorizada`, `Negada`, `Pendente`);
  - o token **mascarado** na tela (para você não vazar o token completo no vídeo);
  - o botão **Copiar token**, que copia o token real para a área de transferência;
  - o texto padrão da atividade pronto para referência.
- **App em primeiro plano (`onMessage`)**: mostra uma `SnackBar` com o título, o texto e um botão **"Estante"**.
- **App em segundo plano (`onBackgroundMessage` e `onMessageOpenedApp`)**: ao tocar na notificação na bandeja do Android, o app abre diretamente na aba **Minha Estante** e exibe o diálogo com a mensagem recebida.
- **App totalmente fechado (`getInitialMessage`)**: também identifica o toque na notificação ao iniciar o aplicativo.

### Como testar o Push pelo Firebase Console
1. Abra o app em um **celular Android físico** (com Google Play Services) ou **emulador Android com Google APIs / Play Store**.
2. Faça login e permita as notificações quando o Android perguntar.
3. Toque no ícone de **sino** no topo direito do app e toque em **Copiar token**.
4. Deixe o aplicativo em **segundo plano** (volte para a tela inicial do Android).
5. No **Firebase Console**, vá em **Engajamento → Messaging → Criar sua primeira campanha → Mensagens de notificação do Firebase**.
6. Preencha:
   - **Título da notificação**: `Próxima Página`
   - **Texto da notificação**: `Próxima Página: escolha um livro para o próximo encontro.`
7. Clique em **Enviar mensagem de teste**, cole o token FCM copiado e clique em **Testar**.
8. Mostre a notificação chegando na barra do Android e toque nela para abrir o aplicativo na estante!

---

## 6. Estado Atual do Seu Computador e o que Falta Fazer Antes de Gravar

Durante a configuração no seu computador, verifiquei o ambiente com `flutter doctor`:
- ✅ **Flutter (`3.47.7`)** e **Dart (`3.13.5`)** estão instalados em `C:\Users\Breni\dev\flutter`.
- ✅ **Google Chrome** está disponível para execução web.
- ⚠️ **Android SDK / Android Studio** ainda **não está instalado** neste computador (necessário se você for compilar e rodar no emulador Android ou celular USB por aqui).
- ⚠️ **`lib/firebase_options.dart`** e **`android/app/google-services.json`** precisam ser vinculados ao **seu projeto no Firebase Console**.

### Checklist rápido para rodar em Android:
1. Instale o **Android Studio** (se ainda não tiver em outro computador) e conclua o assistente inicial do Android SDK + um emulador com **Google Play** (ou habilite a Depuração USB em um celular Android).
2. No Firebase Console, crie seu projeto e ative **Auth (E-mail/Senha)**, **Cloud Firestore** (com as regras de `firestore.rules`) e **Cloud Messaging**.
3. Instale a CLI do Firebase/FlutterFire e rode na pasta do projeto:
   ```bash
   npm install -g firebase-tools
   firebase login
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
   *(Se o `flutter` não estiver no PATH do terminal, adicione `C:\Users\Breni\dev\flutter\bin` e `%LOCALAPPDATA%\Pub\Cache\bin` nas Variáveis de Ambiente do Windows.)*
4. Rode `flutter run` no emulador ou celular Android.

---

## 7. Roteiro Sugerido para o Vídeo (4 a 7 minutos)

Use contas de teste (ex.: `clube.teste@exemplo.com`) e **nunca mostre senhas, chaves privadas ou tokens completos na gravação**.

1. **Apresentação (0:00 – 0:45)**:
   - Apareça na câmera, diga seu nome, curso (TADS — IFRO Ariquemes) e que escolheu a **Opção B — Próxima Página**.
   - Explique a proposta: um aplicativo para o clube de leitura pesquisar obras reais na Open Library e organizar indicações na nuvem.
2. **Autenticação (0:45 – 1:40)**:
   - Mostre o cadastro de uma conta de teste (com validação de formulário) ou login, e explique que sem login a estante pessoal não fica acessível.
3. **Busca na Open Library e Ficha da Obra (1:40 – 3:00)**:
   - Pesquise um livro real (ex.: *Dom Casmurro* ou *Machado de Assis*).
   - Mostre os filtros (`Tudo`, `Título`, `Autor`), toque em um livro e mostre a **Ficha da Obra** com capa, autores, ano, sinopse e temas.
4. **Estante Pessoal e Persistência (3:00 – 4:30)**:
   - Salve o livro escrevendo por que ele merece entrar na roda de leitura e escolhendo `Para ler` (mostre o diálogo de confirmação).
   - Vá para **Minha Estante**, altere o status para `Lido`, edite a nota e exclua um item de teste (mostrando a confirmação de exclusão).
   - **Feche e reabra o app** (ou faça sair e entrar novamente) para provar que os livros salvos reaparecem da nuvem.
5. **Desafio Push FCM (4:30 – 5:30)**:
   - Deixe o app em segundo plano no Android.
   - No Firebase Console, envie o teste com o texto: `Próxima Página: escolha um livro para o próximo encontro.`
   - Mostre a notificação chegando no celular/emulador e toque nela para abrir o app.
6. **Explicação do Código (5:30 – 6:45)**:
   - Mostre rapidamente `lib/services/open_library_service.dart` e `lib/models/book_search_item.dart` explicando como o JSON da API vira objetos `BookSearchItem` e `BookWorkDetails`.
   - Mostre `lib/services/shelf_service.dart` e `firestore.rules` explicando como `users/{uid}/books` + `request.auth.uid == userId` protegem a coleção de cada usuário.
7. **Finalização**:
   - Suba o vídeo no YouTube como **Não listado**, teste em aba anônima e envie o link ao professor Andrey.
