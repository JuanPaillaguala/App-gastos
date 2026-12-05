import 'package:material_ui/material_ui.dart';

import '../categories.dart';
import '../data.dart';
import '../format.dart';

class RecurringScreen extends StatelessWidget {
  final Group group;
  const RecurringScreen({super.key, required this.group});

  @override
  Widget build(BuildContext context) {
    final g = group;
    return Scaffold(
      appBar: AppBar(title: const Text('Gastos recurrentes')),
      body: StreamBuilder<List<Recurring>>(
        stream: Repo.recurring(g.id),
        builder: (context, snap) {
          final list = snap.data;
          if (list == null) return const Center(child: CircularProgressIndicator());
          if (list.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                    'No hay gastos recurrentes.\n\nAl agregar un gasto, activa '
                    '"Repetir todos los meses" (arriendo, Netflix, cuentas...).',
                    textAlign: TextAlign.center),
              ),
            );
          }
          return ListView(children: [
            for (final r in list)
              ListTile(
                leading: Icon(categoryById(r.template['category'] as String?, g.customCategories).icon),
                title: Text(r.description),
                subtitle: Text('${money(r.amount)} · día ${r.day} de cada mes'
                    '${r.active ? '' : ' · en pausa'}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Switch(
                    value: r.active,
                    onChanged: (v) => Repo.setRecurringActive(g.id, r.id, v),
                  ),
                  IconButton(
                    tooltip: 'Eliminar',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text('¿Dejar de repetir "${r.description}"?'),
                          content: const Text('Los gastos ya creados no se borran.'),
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
                      if (ok == true) Repo.deleteRecurring(g.id, r.id);
                    },
                  ),
                ]),
              ),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                  'Se crean solos cuando alguien abre la app desde el día indicado. '
                  'Si quieres cambiar el monto, elimínalo y crea uno nuevo.'),
            ),
          ]);
        },
      ),
    );
  }
}
