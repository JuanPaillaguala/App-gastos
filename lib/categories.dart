import 'package:material_ui/material_ui.dart';

class Category {
  final String id;
  final String name;
  final IconData icon;
  final bool custom;
  final String? iconKey; // solo categorías propias
  const Category(this.id, this.name, this.icon,
      {this.custom = false, this.iconKey});
}

/// Categorías de gastos incluidas. Los id no se cambian nunca (están en los
/// datos guardados); el nombre sí se puede ajustar.
const categories = <Category>[
  Category('supermercado', 'Supermercado', Icons.shopping_cart),
  Category('comida', 'Comida y restaurantes', Icons.restaurant),
  Category('casa', 'Casa (arriendo, dividendo, mantención)', Icons.home),
  Category('cuentas', 'Servicios de casa (luz, agua, gas, internet)', Icons.receipt_long),
  Category('suscripciones', 'Suscripciones (Netflix, Spotify...)', Icons.subscriptions),
  Category('transporte', 'Transporte / Bencina', Icons.directions_car),
  Category('salud', 'Salud', Icons.medical_services),
  Category('belleza', 'Belleza y cuidado personal', Icons.spa),
  Category('entretencion', 'Entretención', Icons.movie),
  Category('viajes', 'Viajes', Icons.flight),
  Category('ropa', 'Ropa', Icons.checkroom),
  Category('mascotas', 'Mascotas', Icons.pets),
  Category('regalos', 'Regalos', Icons.card_giftcard),
  Category('otros', 'Otros', Icons.category),
];

/// Categorías de ingresos (solo en finanzas personales).
const incomeCategories = <Category>[
  Category('sueldo', 'Sueldo', Icons.work),
  Category('bonos', 'Bonos y extras', Icons.star),
  Category('ventas', 'Ventas', Icons.sell),
  Category('reembolsos', 'Reembolsos', Icons.undo),
  Category('otros_ingresos', 'Otros ingresos', Icons.savings),
];

/// Categoría interna de los pagos (no aparece al crear gastos).
const paymentCategory = Category('pago', 'Pago', Icons.payments);

/// Íconos disponibles para categorías propias.
const customIcons = <String, IconData>{
  'star': Icons.star,
  'favorite': Icons.favorite,
  'school': Icons.school,
  'child': Icons.child_care,
  'fitness': Icons.fitness_center,
  'coffee': Icons.local_cafe,
  'bar': Icons.local_bar,
  'phone': Icons.smartphone,
  'computer': Icons.computer,
  'tools': Icons.build,
  'garden': Icons.yard,
  'baby': Icons.stroller,
  'book': Icons.menu_book,
  'music': Icons.music_note,
  'sports': Icons.sports_soccer,
  'gift': Icons.redeem,
  'bank': Icons.account_balance,
  'card': Icons.credit_card,
  'church': Icons.volunteer_activism,
  'party': Icons.celebration,
  'cleaning': Icons.cleaning_services,
  'car_repair': Icons.car_repair,
  'pharmacy': Icons.local_pharmacy,
  'other': Icons.label,
};

Category customCategory(Map<String, dynamic> m) => Category(
      m['id'] as String,
      m['name'] as String? ?? '',
      customIcons[m['icon']] ?? Icons.label,
      custom: true,
      iconKey: m['icon'] as String?,
    );

/// Busca una categoría por id entre todas (incluidas las propias [extra]).
Category categoryById(String? id, [List<Category> extra = const []]) {
  if (id == 'pago') return paymentCategory;
  for (final c in [...categories, ...incomeCategories, ...extra]) {
    if (c.id == id) return c;
  }
  return categories.last;
}
