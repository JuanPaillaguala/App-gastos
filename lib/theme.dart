import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

class AppPalette {
  final String id;
  final String name;
  final Color seed;
  const AppPalette(this.id, this.name, this.seed);
}

/// Colores que cada persona puede elegir para su app.
const palettes = <AppPalette>[
  AppPalette('menta', 'Verde menta', Color(0xFF16B58F)),
  AppPalette('rosado', 'Rosado', Color(0xFFE8508A)),
  AppPalette('lila', 'Lila', Color(0xFF8E6BD8)),
  AppPalette('azul', 'Azul', Color(0xFF2F7DE1)),
  AppPalette('coral', 'Coral', Color(0xFFF2734F)),
  AppPalette('vino', 'Vino', Color(0xFFA3204A)),
  AppPalette('oliva', 'Oliva', Color(0xFF6B8E23)),
  AppPalette('grafito', 'Grafito', Color(0xFF5F6B7A)),
];

AppPalette paletteById(String? id) =>
    palettes.firstWhere((p) => p.id == id, orElse: () => palettes.first);

class ThemePrefs {
  final String palette;
  final ThemeMode mode;
  const ThemePrefs(this.palette, this.mode);
}

ThemeMode _mode(String? s) => switch (s) {
      'claro' => ThemeMode.light,
      'oscuro' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

String modeId(ThemeMode m) => switch (m) {
      ThemeMode.light => 'claro',
      ThemeMode.dark => 'oscuro',
      _ => 'sistema',
    };

/// Escucha las preferencias de color guardadas en users/{uid}.
class ThemeController extends ValueNotifier<ThemePrefs> {
  ThemeController() : super(const ThemePrefs('menta', ThemeMode.system)) {
    _auth = FirebaseAuth.instance.authStateChanges().listen(_onUser);
  }

  late final StreamSubscription<User?> _auth;
  StreamSubscription? _doc;

  void _onUser(User? u) {
    _doc?.cancel();
    if (u == null) {
      value = const ThemePrefs('menta', ThemeMode.system);
      return;
    }
    _doc = FirebaseFirestore.instance
        .collection('users')
        .doc(u.uid)
        .snapshots()
        .listen((d) {
      final data = d.data() ?? {};
      value = ThemePrefs(
        data['theme'] as String? ?? 'menta',
        _mode(data['themeMode'] as String?),
      );
    }, onError: (_) {});
  }

  static Future<void> save(String palette, ThemeMode mode) {
    final u = FirebaseAuth.instance.currentUser!;
    return FirebaseFirestore.instance.collection('users').doc(u.uid).set(
        {'theme': palette, 'themeMode': modeId(mode)}, SetOptions(merge: true));
  }

  @override
  void dispose() {
    _auth.cancel();
    _doc?.cancel();
    super.dispose();
  }
}

ThemeData buildTheme(Color seed, Brightness b) {
  final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: b);
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  return base.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 2,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      shape: const StadiumBorder(),
    ),
    chipTheme: base.chipTheme.copyWith(shape: const StadiumBorder()),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 16),
    ),
  );
}

/// Colores fijos para "te deben" y "debes" (con texto, nunca solo color).
Color positiveColor(BuildContext c) =>
    Theme.of(c).brightness == Brightness.dark ? const Color(0xFF4CD6A8) : const Color(0xFF0E8A63);
Color negativeColor(BuildContext c) =>
    Theme.of(c).brightness == Brightness.dark ? const Color(0xFFFF9A6B) : const Color(0xFFD0562A);

/// Pantalla para elegir color y modo.
class AppearanceScreen extends StatefulWidget {
  final bool firstTime;
  const AppearanceScreen({super.key, this.firstTime = false});
  @override
  State<AppearanceScreen> createState() => _AppearanceScreenState();
}

class _AppearanceScreenState extends State<AppearanceScreen> {
  String? _palette;
  ThemeMode? _mode;

  @override
  Widget build(BuildContext context) {
    final ctrl = themeController.value;
    final palette = _palette ?? ctrl.palette;
    final mode = _mode ?? ctrl.mode;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.firstTime ? 'Elige tu color' : 'Apariencia'),
        automaticallyImplyLeading: !widget.firstTime,
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (widget.firstTime)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: Text('Cada persona elige el color de su app. '
                'Lo puedes cambiar cuando quieras desde el menú.'),
          ),
        Text('Color', style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.8,
          children: [
            for (final p in palettes)
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  setState(() => _palette = p.id);
                  ThemeController.save(p.id, mode);
                },
                child: Column(children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: p.seed,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: p.id == palette ? theme.colorScheme.onSurface : Colors.transparent,
                        width: 3,
                      ),
                    ),
                    child: p.id == palette
                        ? const Icon(Icons.check, color: Colors.white)
                        : null,
                  ),
                  const SizedBox(height: 6),
                  Text(p.name, textAlign: TextAlign.center, style: theme.textTheme.labelSmall),
                ]),
              ),
          ],
        ),
        const SizedBox(height: 24),
        Text('Modo', style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(value: ThemeMode.system, label: Text('Automático'), icon: Icon(Icons.brightness_auto)),
            ButtonSegment(value: ThemeMode.light, label: Text('Claro'), icon: Icon(Icons.light_mode)),
            ButtonSegment(value: ThemeMode.dark, label: Text('Oscuro'), icon: Icon(Icons.dark_mode)),
          ],
          selected: {mode},
          onSelectionChanged: (v) {
            setState(() => _mode = v.first);
            ThemeController.save(palette, v.first);
          },
        ),
        if (widget.firstTime) ...[
          const SizedBox(height: 32),
          FilledButton(
            onPressed: () {
              ThemeController.save(palette, mode);
              Navigator.pop(context);
            },
            child: const Text('Listo'),
          ),
        ],
      ]),
    );
  }
}

final themeController = ThemeController();
