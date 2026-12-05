import 'package:material_ui/material_ui.dart';

import '../categories.dart';
import '../data.dart';

/// Diálogo para crear una categoría propia en el grupo [g].
Future<Category?> showNewCategoryDialog(BuildContext context, Group g) async {
  final name = TextEditingController();
  var icon = customIcons.keys.first;
  String? parent; // null = familia propia
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Nueva categoría'),
        content: SizedBox(
          width: 320,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              initialValue: parent,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Dentro de la familia'),
              items: [
                const DropdownMenuItem<String?>(
                    value: null, child: Text('Ninguna (es una familia nueva)')),
                for (final f in families)
                  DropdownMenuItem<String?>(value: f.id, child: Text(f.name)),
                for (final f in g.customCategories.where((c) => c.parent == null))
                  DropdownMenuItem<String?>(value: f.id, child: Text(f.name)),
              ],
              onChanged: (v) => setState(() => parent = v),
            ),
            const SizedBox(height: 16),
            Wrap(spacing: 4, runSpacing: 4, children: [
              for (final e in customIcons.entries)
                IconButton(
                  isSelected: e.key == icon,
                  style: IconButton.styleFrom(
                    backgroundColor: e.key == icon
                        ? Theme.of(ctx).colorScheme.primaryContainer
                        : null,
                  ),
                  icon: Icon(e.value),
                  onPressed: () => setState(() => icon = e.key),
                ),
            ]),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Crear')),
        ],
      ),
    ),
  );
  final n = name.text.trim();
  if (ok != true || n.isEmpty) return null;
  final id = Repo.addCategory(g.id, n, icon, parent: parent);
  return Category(id, n, customIcons[icon]!,
      parent: parent, custom: true, iconKey: icon);
}

/// Lista de categorías del grupo, con las propias editables.
class CategoriesScreen extends StatelessWidget {
  final String groupId;
  const CategoriesScreen(this.groupId, {super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Group>(
      stream: Repo.group(groupId),
      builder: (context, snap) {
        final g = snap.data;
        if (g == null) {
          return Scaffold(
              appBar: AppBar(),
              body: const Center(child: CircularProgressIndicator()));
        }
        final theme = Theme.of(context);
        return Scaffold(
          appBar: AppBar(title: const Text('Categorías')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => showNewCategoryDialog(context, g),
            icon: const Icon(Icons.add),
            label: const Text('Nueva'),
          ),
          body: ListView(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text('Propias de este grupo', style: theme.textTheme.titleSmall),
            ),
            if (g.customCategories.isEmpty)
              const ListTile(
                  title: Text('Aún no hay. Toca "Nueva" para crear una.')),
            for (final c in g.customCategories)
              ListTile(
                leading: Icon(c.icon),
                title: Text(c.name),
                subtitle: Text(c.parent == null
                    ? 'Familia propia'
                    : 'Dentro de ${familyOf(c, g.customCategories).name}'),
                trailing: IconButton(
                  tooltip: 'Eliminar',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text('¿Eliminar "${c.name}"?'),
                        content: const Text(
                            'Los gastos que la usan quedarán como "Otros".'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Cancelar')),
                          FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Eliminar')),
                        ],
                      ),
                    );
                    if (ok == true) Repo.removeCategory(g.id, c);
                  },
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
              child: Text('Incluidas', style: theme.textTheme.titleSmall),
            ),
            for (final c in [...categories, if (g.personal) ...incomeCategories])
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.only(left: c.parent == null ? 16 : 48, right: 16),
                leading: Icon(c.icon),
                title: Text(c.name,
                    style: c.parent == null
                        ? const TextStyle(fontWeight: FontWeight.w600)
                        : null),
              ),
            const SizedBox(height: 96),
          ]),
        );
      },
    );
  }
}
