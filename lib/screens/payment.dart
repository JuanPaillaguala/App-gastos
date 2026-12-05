import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../format.dart';

/// Diálogo para registrar un pago (saldar cuentas).
Future<void> showPaymentDialog(BuildContext context, Group g,
    {String? from, String? to, int? amount}) async {
  final members = g.members;
  if (members.length < 2) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Necesitas al menos 2 personas en el grupo.')));
    return;
  }
  var f = from ?? me.uid;
  var t = to ?? members.firstWhere((u) => u != f);
  final ctrl = TextEditingController(text: amount == null ? '' : thousands(amount));
  var date = DateTime.now();

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Registrar pago'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            initialValue: f,
            decoration: const InputDecoration(labelText: 'Quién paga'),
            items: [
              for (final u in members)
                DropdownMenuItem(value: u, child: Text(g.nameOf(u))),
            ],
            onChanged: (v) => setState(() {
              f = v!;
              if (t == f) t = members.firstWhere((u) => u != f);
            }),
          ),
          DropdownButtonFormField<String>(
            key: ValueKey('to-$f'),
            initialValue: t,
            decoration: const InputDecoration(labelText: 'A quién'),
            items: [
              for (final u in members.where((u) => u != f))
                DropdownMenuItem(value: u, child: Text(g.nameOf(u))),
            ],
            onChanged: (v) => setState(() => t = v!),
          ),
          TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Monto', prefixText: '\$ '),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.calendar_today, size: 18),
              label: Text(shortDate(date)),
              onPressed: () async {
                final d = await showDatePicker(
                    context: ctx,
                    initialDate: date,
                    firstDate: DateTime(2015),
                    lastDate: DateTime.now());
                if (d != null) setState(() => date = d);
              },
            ),
          ),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final a = parseMoney(ctrl.text) ?? 0;
              if (a <= 0) return;
              Repo.savePayment(g.id, f, t, a, date);
              Navigator.pop(ctx);
            },
            child: const Text('Registrar'),
          ),
        ],
      ),
    ),
  );
}

/// Diálogo de un pago existente: ver y eliminar.
Future<void> showPaymentDetail(BuildContext context, Group g, Expense e) async {
  final to = e.splits.keys.first;
  final del = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Pago'),
      content: Text(
          '${g.nameOf(e.paidBy)} le pagó ${money(e.amount)} a ${g.nameOf(to)} '
          'el ${shortDate(e.date)}.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cerrar')),
      ],
    ),
  );
  if (del == true) Repo.deleteExpense(g.id, e.id);
}
