import 'package:material_ui/material_ui.dart';

/// Una categoría. Si [parent] es null es una "familia" (ej: Servicios de casa);
/// si no, es una subcategoría de esa familia (ej: Luz).
class Category {
  final String id;
  final String name;
  final IconData icon;
  final String? parent;
  final bool custom;
  final String? iconKey; // solo categorías propias
  const Category(this.id, this.name, this.icon,
      {this.parent, this.custom = false, this.iconKey});

  bool get isFamily => parent == null;
}

// Los id no se cambian nunca (están en los datos guardados).
const _f = <Category>[
  Category('casa', 'Casa', Icons.home),
  Category('cuentas', 'Servicios de casa', Icons.receipt_long),
  Category('alimentacion', 'Alimentación', Icons.local_grocery_store),
  Category('transporte', 'Transporte', Icons.directions_car),
  Category('salud', 'Salud', Icons.medical_services),
  Category('belleza', 'Belleza y cuidado personal', Icons.spa),
  Category('suscripciones', 'Suscripciones', Icons.subscriptions),
  Category('entretencion', 'Entretención', Icons.movie),
  Category('viajes', 'Viajes', Icons.flight),
  Category('ropa', 'Ropa y calzado', Icons.checkroom),
  Category('mascotas', 'Mascotas', Icons.pets),
  Category('regalos', 'Regalos', Icons.card_giftcard),
  Category('educacion', 'Educación', Icons.school),
  Category('otros', 'Otros', Icons.category),
];

const _s = <Category>[
  Category('arriendo', 'Arriendo / Dividendo', Icons.house, parent: 'casa'),
  Category('gastos_comunes', 'Gastos comunes', Icons.apartment, parent: 'casa'),
  Category('mantencion_casa', 'Mantención y reparaciones', Icons.build, parent: 'casa'),
  Category('hogar', 'Muebles y artículos del hogar', Icons.chair, parent: 'casa'),
  Category('limpieza', 'Artículos de limpieza', Icons.cleaning_services, parent: 'casa'),
  Category('luz', 'Luz', Icons.lightbulb, parent: 'cuentas'),
  Category('agua', 'Agua', Icons.water_drop, parent: 'cuentas'),
  Category('gas', 'Gas', Icons.local_fire_department, parent: 'cuentas'),
  Category('internet', 'Internet', Icons.wifi, parent: 'cuentas'),
  Category('telefono', 'Teléfono / Celular', Icons.smartphone, parent: 'cuentas'),
  Category('tv', 'TV cable', Icons.tv, parent: 'cuentas'),
  Category('supermercado', 'Supermercado', Icons.shopping_cart, parent: 'alimentacion'),
  Category('feria', 'Feria / Verdulería', Icons.eco, parent: 'alimentacion'),
  Category('panaderia', 'Panadería', Icons.bakery_dining, parent: 'alimentacion'),
  Category('comida', 'Restaurantes', Icons.restaurant, parent: 'alimentacion'),
  Category('delivery', 'Delivery', Icons.delivery_dining, parent: 'alimentacion'),
  Category('cafe', 'Café y snacks', Icons.local_cafe, parent: 'alimentacion'),
  Category('alcohol', 'Alcohol', Icons.local_bar, parent: 'alimentacion'),
  Category('bencina', 'Bencina', Icons.local_gas_station, parent: 'transporte'),
  Category('transporte_publico', 'Transporte público', Icons.directions_bus, parent: 'transporte'),
  Category('taxi', 'Uber / Taxi', Icons.local_taxi, parent: 'transporte'),
  Category('estacionamiento', 'Estacionamiento / TAG', Icons.local_parking, parent: 'transporte'),
  Category('auto', 'Mantención y seguro del auto', Icons.car_repair, parent: 'transporte'),
  Category('consultas', 'Consultas médicas', Icons.local_hospital, parent: 'salud'),
  Category('farmacia', 'Farmacia', Icons.local_pharmacy, parent: 'salud'),
  Category('examenes', 'Exámenes', Icons.biotech, parent: 'salud'),
  Category('dental', 'Dental', Icons.mood, parent: 'salud'),
  Category('seguro_salud', 'Isapre / Seguro', Icons.health_and_safety, parent: 'salud'),
  Category('peluqueria', 'Peluquería', Icons.content_cut, parent: 'belleza'),
  Category('cosmeticos', 'Cosméticos', Icons.face, parent: 'belleza'),
  Category('streaming', 'Streaming (Netflix, Disney...)', Icons.live_tv, parent: 'suscripciones'),
  Category('musica', 'Música', Icons.music_note, parent: 'suscripciones'),
  Category('apps', 'Apps y software', Icons.apps, parent: 'suscripciones'),
  Category('gimnasio', 'Gimnasio', Icons.fitness_center, parent: 'suscripciones'),
  Category('salidas', 'Salidas', Icons.nightlife, parent: 'entretencion'),
  Category('cine', 'Cine y eventos', Icons.theaters, parent: 'entretencion'),
  Category('juegos', 'Juegos', Icons.sports_esports, parent: 'entretencion'),
  Category('deportes', 'Deportes', Icons.sports_soccer, parent: 'entretencion'),
  Category('pasajes', 'Pasajes', Icons.airplane_ticket, parent: 'viajes'),
  Category('alojamiento', 'Alojamiento', Icons.hotel, parent: 'viajes'),
  Category('veterinario', 'Veterinario', Icons.healing, parent: 'mascotas'),
  Category('comida_mascota', 'Comida de mascota', Icons.set_meal, parent: 'mascotas'),
  Category('cursos', 'Cursos', Icons.cast_for_education, parent: 'educacion'),
  Category('libros', 'Libros', Icons.menu_book, parent: 'educacion'),
  Category('electronica', 'Electrónica', Icons.devices, parent: 'otros'),
  Category('seguros', 'Seguros', Icons.verified_user, parent: 'otros'),
];

/// Todas las categorías de gastos incluidas: cada familia seguida de sus
/// subcategorías.
final List<Category> categories = [
  for (final f in _f) ...[f, ..._s.where((s) => s.parent == f.id)],
];

/// Solo las familias.
const families = _f;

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
      parent: m['parent'] as String?,
      custom: true,
      iconKey: m['icon'] as String?,
    );

/// Busca una categoría por id entre todas (incluidas las propias [extra]).
Category categoryById(String? id, [List<Category> extra = const []]) {
  if (id == 'pago') return paymentCategory;
  for (final c in categories) {
    if (c.id == id) return c;
  }
  for (final c in [...incomeCategories, ...extra]) {
    if (c.id == id) return c;
  }
  return _f.last;
}

/// La familia de una categoría (ella misma si ya es familia).
Category familyOf(Category c, [List<Category> extra = const []]) {
  if (c.parent == null) return c;
  return categoryById(c.parent, extra);
}

/// "Servicios de casa › Luz" (o solo el nombre si es familia).
String fullName(Category c, [List<Category> extra = const []]) =>
    c.parent == null ? c.name : '${familyOf(c, extra).name} › ${c.name}';

/// Todas las categorías de gasto de un grupo, ordenadas por familia, con las
/// propias dentro de su familia (o al final si son familia propia).
List<Category> allExpenseCategories(List<Category> custom) {
  final out = <Category>[];
  for (final f in _f) {
    out.add(f);
    out.addAll(_s.where((s) => s.parent == f.id));
    out.addAll(custom.where((c) => c.parent == f.id));
  }
  for (final c in custom.where((c) => c.parent == null)) {
    out.add(c);
    out.addAll(custom.where((s) => s.parent == c.id));
  }
  return out;
}
