import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'firebase_web.dart';
import 'screens/home.dart';
import 'screens/login.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: kIsWeb ? webFirebaseOptions : null);
  await initializeDateFormatting('es');
  runApp(const GastosApp());
}

class GastosApp extends StatelessWidget {
  const GastosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemePrefs>(
      valueListenable: themeController,
      builder: (context, prefs, _) => _app(prefs),
    );
  }

  Widget _app(ThemePrefs prefs) {
    final seed = paletteById(prefs.palette).seed;
    return MaterialApp(
      title: 'App Gastos',
      debugShowCheckedModeBanner: false,
      locale: const Locale('es', 'CL'),
      supportedLocales: const [Locale('es', 'CL'), Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      themeMode: prefs.mode,
      theme: buildTheme(seed, Brightness.light),
      darkTheme: buildTheme(seed, Brightness.dark),
      home: const AuthGate(),
      builder: (context, child) => _WideFrame(child: child!),
    );
  }
}

/// En pantallas anchas (PC) la app se muestra centrada como una columna,
/// para que las listas y gráficos no queden estirados.
class _WideFrame extends StatelessWidget {
  final Widget child;
  const _WideFrame({required this.child});

  static const maxWidth = 900.0;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (mq.size.width <= maxWidth + 40) return child;
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: Container(
          width: maxWidth,
          decoration: BoxDecoration(boxShadow: [
            BoxShadow(color: scheme.shadow.withValues(alpha: 0.12), blurRadius: 24),
          ]),
          child: MediaQuery(
            data: mq.copyWith(size: Size(maxWidth, mq.size.height)),
            child: ClipRect(child: child),
          ),
        ),
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final user = snap.data;
        if (user == null) return const LoginScreen();
        return _AccessCheck(key: ValueKey(user.uid), user: user);
      },
    );
  }
}

/// Revisa que la cuenta esté autorizada. Las reglas de Firestore solo dejan
/// leer config/app a los correos permitidos, así que si la base de datos
/// responde "sin permiso" se cierra la sesión. (La lista de correos no va en
/// la app: solo está en las reglas.)
class _AccessCheck extends StatefulWidget {
  final User user;
  const _AccessCheck({super.key, required this.user});

  @override
  State<_AccessCheck> createState() => _AccessCheckState();
}

class _AccessCheckState extends State<_AccessCheck> {
  bool _ok = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    try {
      await FirebaseFirestore.instance
          .doc('config/app')
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 8));
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        loginNotice.value =
            'La cuenta ${widget.user.email ?? ''} no tiene acceso a App Gastos.';
        await signOut();
        return;
      }
      // Sin conexión u otro error: se sigue (las reglas igual protegen).
    } catch (_) {
      // Tiempo agotado: se sigue.
    }
    if (!mounted) return;
    Repo.saveProfile().ignore();
    setState(() => _ok = true);
  }

  @override
  Widget build(BuildContext context) => _ok
      ? const HomeScreen()
      : const Scaffold(body: Center(child: CircularProgressIndicator()));
}
