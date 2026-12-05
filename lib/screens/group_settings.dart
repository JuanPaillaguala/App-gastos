import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../excel_io.dart';
import '../group_style.dart';
import 'categories_screen.dart';
import 'excel_import.dart';
import 'recurring.dart';
import 'import_splitwise.dart';

class GroupSettingsScreen extends StatelessWidget {
  final String groupId;
  const GroupSettingsScreen(this.groupId, {super.key});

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
        Widget header(String t) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(t, style: theme.textTheme.titleSmall),
            );
        return Scaffold(
          appBar: AppBar(title: Text(g.personal ? 'Mis finanzas' : 'Grupo')),
          body: ListView(children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: Text(g.name),
              subtitle: const Text('Cambiar nombre'),
              onTap: () => _rename(context, g),
            ),
            ListTile(
              leading: Icon(groupIcon(g), color: groupColor(g)),
              title: const Text('Ícono y color del grupo'),
              onTap: () async {
                final r = await pickGroupStyle(context, icon: g.icon, color: g.color);
                if (r != null) Repo.setAppearance(g.id, r.$1, r.$2);
              },
            ),
            ListTile(
              leading: const Icon(Icons.repeat),
              title: const Text('Gastos recurrentes'),
              subtitle: const Text('Ver, pausar o eliminar'),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => RecurringScreen(group: g))),
            ),
            ListTile(
              leading: const Icon(Icons.category),
              title: const Text('Categorías'),
              subtitle: Text(g.customCategories.isEmpty
                  ? 'Crear categorías propias'
                  : '${g.customCategories.length} propias'),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => CategoriesScreen(g.id))),
            ),
            if (!g.personal) ...[
              const Divider(),
              header('Miembros'),
              for (final u in g.members)
                ListTile(
                  leading: const Icon(Icons.person),
                  title: Text(g.info[u]?.name ?? u),
                  subtitle: Text(g.info[u]?.email ?? ''),
                ),
              const Divider(),
              header('Invitaciones pendientes'),
              if (g.invites.isEmpty) const ListTile(title: Text('Ninguna')),
              for (final e in g.invites)
                ListTile(
                  leading: const Icon(Icons.mail_outline),
                  title: Text(e),
                  subtitle: const Text('Verá la invitación al entrar a la app'),
                  trailing: IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Repo.removeInvite(g.id, e)),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton.tonalIcon(
                  onPressed: () => _invite(context, g),
                  icon: const Icon(Icons.person_add),
                  label: const Text('Invitar por correo'),
                ),
              ),
            ],
            const Divider(),
            header('Excel'),
            ListTile(
              leading: const Icon(Icons.description),
              title: const Text('Descargar plantilla Excel'),
              subtitle: const Text('Con el formato para cargar gastos'),
              onTap: () => _run(context, () => shareTemplate(g)),
            ),
            ListTile(
              leading: const Icon(Icons.upload_file),
              title: const Text('Cargar gastos desde Excel'),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => ExcelImportScreen(group: g))),
            ),
            ListTile(
              leading: const Icon(Icons.save_alt),
              title: const Text('Descargar en Excel'),
              subtitle: const Text('Todos los movimientos (sirve de respaldo)'),
              onTap: () => _run(context, () => shareExport([g])),
            ),
            if (!g.personal) ...[
              const Divider(),
              header('Splitwise'),
              ListTile(
                leading: const Icon(Icons.swap_horiz),
                title: const Text('Importar desde Splitwise'),
                subtitle: const Text('Archivo CSV exportado de un grupo'),
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => ImportSplitwiseScreen(group: g))),
              ),
            ],
            const Divider(),
            ListTile(
              leading: const Icon(Icons.calculate_outlined),
              title: const Text('Recalcular totales'),
              subtitle: const Text('Si algún saldo o gráfico no cuadra'),
              onTap: () => _run(context, () async {
                await Repo.rebuildStats(g.id);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Totales recalculados.')));
                }
              }),
            ),
            const SizedBox(height: 24),
          ]),
        );
      },
    );
  }

  Future<void> _run(BuildContext context, Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo: $e')));
      }
    }
  }

  Future<void> _rename(BuildContext context, Group g) async {
    final c = TextEditingController(text: g.name);
    final ok = await _ask(context, 'Nombre', c);
    if (ok && c.text.trim().isNotEmpty) Repo.renameGroup(g.id, c.text.trim());
  }

  Future<void> _invite(BuildContext context, Group g) async {
    final c = TextEditingController();
    final ok = await _ask(context, 'Correo de Google a invitar', c,
        type: TextInputType.emailAddress);
    if (ok && c.text.contains('@')) Repo.addInvite(g.id, c.text);
  }

  Future<bool> _ask(BuildContext context, String title, TextEditingController c,
      {TextInputType? type}) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, autofocus: true, keyboardType: type),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Aceptar')),
        ],
      ),
    );
    return r == true;
  }
}
