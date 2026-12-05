import 'package:flutter/foundation.dart' show kIsWeb;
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
        if (snap.data == null) return const LoginScreen();
        Repo.saveProfile().ignore();
        return const HomeScreen();
      },
    );
  }
}
