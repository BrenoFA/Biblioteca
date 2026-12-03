import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

/// Handler executado quando uma notificação push chega com o app em segundo plano
/// ou encerrado no Android.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Garante que o Firebase esteja inicializado no isolate de background.
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
}

/// Dados simplificados de uma notificação push recebida via FCM.
class PushNotificationPayload {
  const PushNotificationPayload({
    required this.title,
    required this.body,
    required this.openedFromTap,
  });

  final String title;
  final String body;
  final bool openedFromTap;
}

/// Serviço que integra o Firebase Cloud Messaging (FCM) para pedir permissão,
/// obter o token do dispositivo e reagir ao recebimento e abertura de notificações.
class PushNotificationService {
  PushNotificationService({FirebaseMessaging? messaging})
      : _messagingOverride = messaging;

  final FirebaseMessaging? _messagingOverride;
  FirebaseMessaging get _messaging =>
      _messagingOverride ?? FirebaseMessaging.instance;

  final StreamController<PushNotificationPayload> _notificationController =
      StreamController<PushNotificationPayload>.broadcast();

  Stream<PushNotificationPayload> get notifications =>
      _notificationController.stream;

  AuthorizationStatus _authorizationStatus = AuthorizationStatus.notDetermined;
  AuthorizationStatus get authorizationStatus => _authorizationStatus;

  String? _token;
  String? get token => _token;

  bool _initialized = false;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenedAppSub;
  StreamSubscription<String>? _onTokenRefreshSub;

  /// Texto sugerido para o envio de teste no Console do Firebase.
  static const suggestedTestBody =
      'Próxima Página: escolha um livro para o próximo encontro.';

  /// Retorna uma versão mascarada do token para evitar expor chaves em vídeo.
  String get maskedToken {
    final value = _token;
    if (value == null || value.isEmpty) {
      return 'Indisponível neste dispositivo';
    }
    if (value.length <= 12) return '••••••••';
    return '${value.substring(0, 6)}••••••••••••${value.substring(value.length - 6)}';
  }

  /// Descrição amigável do status de permissão de notificações.
  String get statusLabel {
    return switch (_authorizationStatus) {
      AuthorizationStatus.authorized => 'Autorizada',
      AuthorizationStatus.provisional => 'Provisória',
      AuthorizationStatus.denied => 'Negada',
      AuthorizationStatus.deniedPermanently => 'Bloqueada permanentemente',
      AuthorizationStatus.notDetermined => 'Pendente',
    };
  }

  /// Inicializa listeners e solicita permissão de notificação ao usuário.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      await requestPermission();
      await refreshToken();

      // ignore: deprecated_member_use
      _onTokenRefreshSub = _messaging.onTokenRefresh.listen((newToken) {
        _token = newToken;
      });

      // Notificação recebida com o aplicativo aberto em primeiro plano.
      _onMessageSub = FirebaseMessaging.onMessage.listen((message) {
        _emitMessage(message, openedFromTap: false);
      });

      // Usuário tocou na notificação enquanto o app estava em segundo plano.
      _onOpenedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
        _emitMessage(message, openedFromTap: true);
      });

      // Aplicativo aberto do zero ao tocar em uma notificação push.
      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        _emitMessage(initialMessage, openedFromTap: true);
      }
    } catch (e) {
      debugPrint('FCM não disponível nesta plataforma/ambiente: $e');
    }
  }

  /// Solicita autorização de notificações push ao sistema operacional.
  Future<AuthorizationStatus> requestPermission() async {
    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      _authorizationStatus = settings.authorizationStatus;
      return _authorizationStatus;
    } catch (e) {
      debugPrint('Falha ao solicitar permissão FCM: $e');
      return _authorizationStatus;
    }
  }

  /// Obtém o token atual de registro FCM do dispositivo para envio de teste.
  Future<String?> refreshToken() async {
    try {
      // O Console do Firebase exige o token de registro FCM no envio de teste.
      // ignore: deprecated_member_use
      _token = await _messaging.getToken();
      return _token;
    } catch (e) {
      debugPrint('Não foi possível obter o token FCM: $e');
      return null;
    }
  }

  void _emitMessage(RemoteMessage message, {required bool openedFromTap}) {
    final title = message.notification?.title ??
        (message.data['title'] as String?) ??
        'Próxima Página';
    final body = message.notification?.body ??
        (message.data['body'] as String?) ??
        suggestedTestBody;

    _notificationController.add(
      PushNotificationPayload(
        title: title,
        body: body,
        openedFromTap: openedFromTap,
      ),
    );
  }

  /// Emite uma notificação simulada (uso exclusivo em testes automatizados).
  @visibleForTesting
  void emitTestNotification(PushNotificationPayload payload) {
    _notificationController.add(payload);
  }

  void dispose() {
    _onMessageSub?.cancel();
    _onOpenedAppSub?.cancel();
    _onTokenRefreshSub?.cancel();
    _notificationController.close();
  }
}
