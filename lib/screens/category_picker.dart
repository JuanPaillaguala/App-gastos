import 'package:material_ui/material_ui.dart';

import '../categories.dart';
import '../data.dart';
import 'categories_screen.dart';

/// Hoja inferior para elegir categoría: familias desplegables con sus
/// subcategorías, más un buscador.
Future<Category?> showCategoryPicker(BuildContext context, Group g,
    {bool income = false, List<Category> extra = const []}) {
  return showModalBottomSheet<Category>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _Picker(g: g, income: income, extra: extra),
  );
}

class _Picker extends StatefulWidget {
  final Group g;
  final bool income;
  final List<Category> extra;
  const _Picker({required this.g, required this.income, required this.extra});
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  String _q = '';

  List<Category> get _custom => [...widget.g.customCategories, ...widget.extra];

  String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[á]'), 'a')
      .replaceAll(RegExp('[é]'), 'e')
      .replaceAll(RegExp('[í]'), 'i')
      .replaceAll(RegExp('[ó]'), 'o')
      .replaceAll(RegExp('[ú]'), 'u');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget tile(Category c, {bool indent = false, String? subtitle}) => ListTile(
          contentPadding: EdgeInsets.only(left: indent ? 56 : 16, right: 16),
          leading: Icon(c.icon),
          title: Text(c.name),
          subtitle: subtitle == null ? null : Text(subtitle),
          onTap: () => Navigator.pop(context, c),
        );

    Widget body;
    if (widget.income) {
      body = ListView(children: [for (final c in incomeCategories) tile(c)]);
    } else if (_q.isNotEmpty) {
      final all = allExpenseCategories(_custom);
      final hits = all.where((c) => _norm(c.name).contains(_norm(_q))).toList();
      body = ListView(children: [
        for (final c in hits)
          tile(c, subtitle: c.parent == null ? 'Familia' : familyOf(c, _custom).name),
        if (hits.isEmpty)
          const Padding(
              padding: EdgeInsets.all(24),
              child: Text('No hay categorías con ese nombre.')),
      ]);
    } else {
      final all = allExpenseCategories(_custom);
      final fams = all.where((c) => c.parent == null).toList();
      body = ListView(children: [
        for (final f in fams)
          ExpansionTile(
            leading: Icon(f.icon),
            title: Text(f.name),
            children: [
              tile(Category(f.id, '${f.name} (general)', f.icon), indent: true),
              for (final s in all.where((c) => c.parent == f.id)) tile(s, indent: true),
            ],
          ),
        ListTile(
          leading: const Icon(Icons.add),
          title: const Text('Nueva categoría...'),
          onTap: () async {
            final c = await showNewCategoryDialog(context, widget.g);
            if (c != null && context.mounted) Navigator.pop(context, c);
          },
        ),
      ]);
    }

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.8,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(children: [
            Text(widget.income ? 'Tipo de ingreso' : 'Categoría',
                style: theme.textTheme.titleLarge),
          ]),
        ),
        if (!widget.income)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Buscar (ej: luz, farmacia)',
                isDense: true,
              ),
              onChanged: (v) => setState(() => _q = v.trim()),
            ),
          ),
        Expanded(child: body),
      ]),
    );
  }
}
