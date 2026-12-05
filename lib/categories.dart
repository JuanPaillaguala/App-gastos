import 'package:material_ui/material_ui.dart';

class Category {
  final String id;
  final String name;
  final IconData icon;
  const Category(this.id, this.name, this.icon);
}

const categories = <Category>[
  Category('supermercado', 'Supermercado', Icons.shopping_cart),
  Category('comida', 'Comida y restaurantes', Icons.restaurant),
  Category('casa', 'Arriendo / Dividendo', Icons.home),
  Category('cuentas', 'Cuentas (luz, agua, gas, internet)', Icons.receipt_long),
  Category('transporte', 'Transporte / Bencina', Icons.directions_car),
  Category('salud', 'Salud', Icons.medical_services),
  Category('entretencion', 'Entretención', Icons.movie),
  Category('viajes', 'Viajes', Icons.flight),
  Category('ropa', 'Ropa', Icons.checkroom),
  Category('mascotas', 'Mascotas', Icons.pets),
  Category('regalos', 'Regalos', Icons.card_giftcard),
  Category('otros', 'Otros', Icons.category),
];

Category categoryById(String? id) => id == 'pago'
    ? paymentCategory
    : categories.firstWhere((c) => c.id == id, orElse: () => categories.last);

/// Categoría interna de los pagos (no aparece al crear gastos).
const paymentCategory = Category('pago', 'Pago', Icons.payments);
