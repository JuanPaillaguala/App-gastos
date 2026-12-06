import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';

bool _initialized = false;

/// Mensaje para mostrar en la pantalla de inicio (ej: cuenta sin acceso).
final loginNotice = ValueNotifier<String?>(null);

Future<void> _ensureInit() async {
  if (_initialized) return;
  await GoogleSignIn.instance.initialize();
  _initialized = true;
}

Future<void> signInWithGoogle() async {
  if (kIsWeb) {
    // En el navegador: ventana de Google de Firebase.
    await FirebaseAuth.instance
        .signInWithPopup(GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'}));
    return;
  }
  await _ensureInit();
  final account = await GoogleSignIn.instance.authenticate();
  final idToken = account.authentication.idToken;
  final cred = GoogleAuthProvider.credential(idToken: idToken);
  await FirebaseAuth.instance.signInWithCredential(cred);
}

Future<void> signOut() async {
  if (kIsWeb) {
    await FirebaseAuth.instance.signOut();
    return;
  }
  await _ensureInit();
  await GoogleSignIn.instance.signOut();
  await FirebaseAuth.instance.signOut();
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _login() async {
    loginNotice.value = null;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await signInWithGoogle();
    } on GoogleSignInException catch (e) {
      if (e.code != GoogleSignInExceptionCode.canceled) {
        _error = 'No se pudo iniciar sesión (${e.code.name}).';
      }
    } on FirebaseAuthException catch (e) {
      if (e.code != 'popup-closed-by-user' && e.code != 'cancelled-popup-request') {
        _error = 'Error de Firebase: ${e.code}';
      }
    } catch (e) {
      _error = 'Error: $e';
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.account_balance_wallet,
                  size: 96, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text('App Gastos',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineLarge),
              const SizedBox(height: 8),
              Text('Gastos compartidos y personales',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge),
              const SizedBox(height: 48),
              FilledButton.icon(
                onPressed: _busy ? null : _login,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.login),
                label: const Text('Entrar con Google'),
              ),
              ValueListenableBuilder<String?>(
                valueListenable: loginNotice,
                builder: (context, msg, _) => msg == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Card(
                          color: theme.colorScheme.errorContainer,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(children: [
                              Icon(Icons.block, color: theme.colorScheme.onErrorContainer),
                              const SizedBox(height: 8),
                              Text('Acceso no autorizado',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                      color: theme.colorScheme.onErrorContainer)),
                              const SizedBox(height: 4),
                              Text('$msg\nEntra con una cuenta autorizada.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: theme.colorScheme.onErrorContainer)),
                            ]),
                          ),
                        ),
                      ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: theme.colorScheme.error)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
