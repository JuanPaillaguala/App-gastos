import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'theme.dart';

/// Íconos para grupos.
const groupIcons = <String, IconData>{
  'heart': Icons.favorite,
  'home': Icons.home,
  'people': Icons.people,
  'family': Icons.family_restroom,
  'flight': Icons.flight,
  'beach': Icons.beach_access,
  'car': Icons.directions_car,
  'food': Icons.restaurant,
  'cart': Icons.shopping_cart,
  'party': Icons.celebration,
  'pets': Icons.pets,
  'baby': Icons.child_friendly,
  'work': Icons.work,
  'school': Icons.school,
  'savings': Icons.savings,
  'wallet': Icons.account_balance_wallet,
  'lock': Icons.lock_outline,
  'star': Icons.star,
};

IconData groupIcon(Group g) =>
    groupIcons[g.icon] ?? (g.personal ? Icons.lock_outline : Icons.favorite);

/// Color propio del grupo (o null para usar el del tema de la persona).
Color? groupColor(Group g) => g.color == null ? null : Color(g.color!);

/// Esquema de colores para el encabezado del grupo.
ColorScheme groupScheme(BuildContext context, Group g) {
  final c = groupColor(g);
  if (c == null) return Theme.of(context).colorScheme;
  return ColorScheme.fromSeed(seedColor: c, brightness: Theme.of(context).brightness);
}

/// Diálogo para elegir ícono y color del grupo.
Future<(String?, int?)?> pickGroupStyle(BuildContext context,
    {String? icon, int? color}) {
  var i = icon;
  var c = color;
  return showDialog<(String?, int?)>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final scheme = Theme.of(ctx).colorScheme;
        return AlertDialog(
          title: const Text('Ícono y color'),
          content: SizedBox(
            width: 320,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Color'),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  ChoiceChip(
                    label: const Text('Mi color'),
                    selected: c == null,
                    onSelected: (_) => setState(() => c = null),
                  ),
                  for (final p in palettes)
                    GestureDetector(
                      onTap: () => setState(() => c = p.seed.toARGB32()),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: p.seed,
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: c == p.seed.toARGB32() ? scheme.onSurface : Colors.transparent,
                              width: 3),
                        ),
                      ),
                    ),
                ]),
                const SizedBox(height: 16),
                const Text('Ícono'),
                const SizedBox(height: 8),
                Wrap(spacing: 4, runSpacing: 4, children: [
                  for (final e in groupIcons.entries)
                    IconButton(
                      isSelected: i == e.key,
                      style: IconButton.styleFrom(
                          backgroundColor: i == e.key ? scheme.primaryContainer : null),
                      icon: Icon(e.value),
                      onPressed: () => setState(() => i = e.key),
                    ),
                ]),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, (i, c)), child: const Text('Listo')),
          ],
        );
      },
    ),
  );
}
