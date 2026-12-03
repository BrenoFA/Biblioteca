// Arquivo modelo de configuração do Firebase.
// Substitua executando `flutterfire configure` na raiz do projeto.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions ainda não configurado para esta plataforma. '
          'Execute "flutterfire configure" para gerar este arquivo automaticamente.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBjWHMsjT2b-pSAyI5diHQQKmuQafStX7Y',
    appId: '1:818131035985:web:c38cc785e4d2001cb59570',
    messagingSenderId: '818131035985',
    projectId: 'biblioteca-app-2026',
    authDomain: 'biblioteca-app-2026.firebaseapp.com',
    storageBucket: 'biblioteca-app-2026.firebasestorage.app',
    measurementId: 'G-NBERJEFGSJ',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBGhTXGWN8prvigNvaV7VI1kuzOq1ilDPY',
    appId: '1:818131035985:android:8254ebc1855e0dd1b59570',
    messagingSenderId: '818131035985',
    projectId: 'biblioteca-app-2026',
    storageBucket: 'biblioteca-app-2026.firebasestorage.app',
  );
}
