import 'package:firebase_core/firebase_core.dart';

/// Configuración de la app web (Firebase > Configuración del proyecto >
/// Tus apps > App Gastos web). No es secreta: la seguridad está en las reglas.
const webFirebaseOptions = FirebaseOptions(
  apiKey: 'AIzaSyDQMqyrZQRWvCJWK5soxfy-Nmdh1vuVlbE',
  appId: '1:710586065667:web:2e879105de5e19aa043f36',
  messagingSenderId: '710586065667',
  projectId: 'app-gastos-4b280',
  authDomain: 'app-gastos-4b280.firebaseapp.com',
  storageBucket: 'app-gastos-4b280.firebasestorage.app',
  measurementId: 'G-RJFKQENHZT',
);
