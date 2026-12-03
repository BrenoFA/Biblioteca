import 'package:firebase_auth/firebase_auth.dart';

/// Exceção amigável para falhas de autenticação.
class AuthException implements Exception {
  const AuthException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Serviço responsável por cadastro, login e logout via Firebase Authentication.
class AuthService {
  AuthService({FirebaseAuth? auth}) : _authOverride = auth;

  final FirebaseAuth? _authOverride;
  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  /// Stream reativa que informa login, logout e atualizações do perfil (como nome).
  Stream<User?> get authStateChanges => _auth.userChanges();

  String? _pendingDisplayName;

  /// Nome informado no cadastro enquanto o Firebase Auth sincroniza o perfil.
  String? get pendingDisplayName => _pendingDisplayName;

  /// Usuário atualmente autenticado, ou `null` se deslogado.
  User? get currentUser => _auth.currentUser;

  /// Entra com e-mail e senha.
  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapErrorCode(e.code));
    } catch (_) {
      throw const AuthException(
        'Não foi possível entrar agora. Tente novamente.',
      );
    }
  }

  /// Cria uma nova conta com nome, e-mail e senha.
  Future<UserCredential> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final trimmedName = name.trim();
    _pendingDisplayName = trimmedName.isEmpty ? null : trimmedName;
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      if (trimmedName.isNotEmpty) {
        await credential.user?.updateDisplayName(trimmedName);
        await credential.user?.reload();
      }
      return credential;
    } on FirebaseAuthException catch (e) {
      _pendingDisplayName = null;
      throw AuthException(mapErrorCode(e.code));
    } catch (_) {
      _pendingDisplayName = null;
      throw const AuthException(
        'Não foi possível concluir o cadastro. Tente novamente.',
      );
    }
  }

  /// Encerra a sessão atual do usuário.
  Future<void> signOut() async {
    _pendingDisplayName = null;
    await _auth.signOut();
  }

  /// Traduz os códigos de erro do Firebase Auth para mensagens claras em português.
  static String mapErrorCode(String code) {
    return switch (code) {
      'invalid-email' => 'O endereço de e-mail informado não é válido.',
      'user-disabled' => 'Esta conta foi desativada.',
      'user-not-found' => 'Nenhuma conta foi encontrada com este e-mail.',
      'wrong-password' => 'Senha incorreta. Confira e tente novamente.',
      'invalid-credential' =>
        'E-mail ou senha inválidos. Verifique os dados informados.',
      'email-already-in-use' =>
        'Este e-mail já está cadastrado. Tente entrar na sua conta.',
      'weak-password' =>
        'A senha é muito fraca. Escolha uma senha com pelo menos 6 caracteres.',
      'operation-not-allowed' =>
        'Login com e-mail e senha não está ativado no Firebase Console.',
      'too-many-requests' =>
        'Muitas tentativas seguidas. Aguarde alguns instantes e tente de novo.',
      'network-request-failed' =>
        'Falha de conexão. Verifique sua internet para continuar.',
      'channel-error' => 'Preencha e-mail e senha para continuar.',
      _ => 'Erro de autenticação ($code). Tente novamente.',
    };
  }
}
