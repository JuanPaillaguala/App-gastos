/// Sugerencia de categoría según la descripción del gasto.
///
/// Todo funciona en el teléfono, sin servicios externos ni lecturas extra:
///  1. Memoria del grupo: qué categoría usaron antes para esa descripción
///     (se guarda en el documento del grupo, campo `catMemory`).
///  2. Palabras de la memoria: si una palabra siempre fue a la misma categoría.
///  3. Diccionario base con comercios y palabras comunes en Chile.
library;

/// Máximo de descripciones recordadas por grupo.
const catMemoryMax = 1500;

/// Pasa a minúsculas, quita tildes, números y signos.
String normalizeDesc(String s) {
  const from = 'áàäâãéèëêíìïîóòöôõúùüûñç';
  const to = 'aaaaaeeeeiiiiooooouuuunc';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = from.indexOf(ch);
    final c = i >= 0 ? to[i] : ch;
    b.write(RegExp(r'[a-z]').hasMatch(c) ? c : ' ');
  }
  return b.toString().split(' ').where((w) => w.isNotEmpty).join(' ');
}

/// Clave con la que se recuerda una descripción ('' = no se recuerda).
String memoryKey(String desc) {
  final n = normalizeDesc(desc);
  if (n.length < 2) return '';
  return n.length > 60 ? n.substring(0, 60).trim() : n;
}

const _stop = {
  'de', 'del', 'la', 'las', 'el', 'los', 'en', 'y', 'con', 'para', 'por',
  'un', 'una', 'al', 'a', 'mes', 'pago', 'compra', 'cuenta', 'mi', 'su',
};

/// Diccionario base: palabra o frase (ya normalizada) -> categoría.
/// Una palabra coincide si una palabra de la descripción empieza con ella
/// (ej: "farmacia" coincide con "farmacias").
const baseKeywords = <String, String>{
  // Servicios de casa
  'enel': 'luz', 'cge': 'luz', 'chilquinta': 'luz', 'saesa': 'luz',
  'frontel': 'luz', 'luz': 'luz', 'electricidad': 'luz',
  'aguas andinas': 'agua', 'essbio': 'agua', 'esval': 'agua',
  'nuevosur': 'agua', 'aguas': 'agua', 'agua': 'agua',
  'metrogas': 'gas', 'lipigas': 'gas', 'abastible': 'gas', 'gasco': 'gas',
  'balon': 'gas', 'gas': 'gas',
  'vtr': 'internet', 'gtd': 'internet',
  'internet': 'internet', 'fibra': 'internet', 'wifi': 'internet',
  'entel': 'telefono', 'movistar': 'telefono', 'wom': 'telefono',
  'claro': 'telefono', 'virgin': 'telefono', 'celular': 'telefono',
  'telefono': 'telefono', 'recarga': 'telefono',
  'directv': 'tv', 'cable': 'tv', 'tv': 'tv',
  // Casa
  'arriendo': 'arriendo', 'dividendo': 'arriendo',
  'gastos comunes': 'gastos_comunes', 'gasto comun': 'gastos_comunes',
  'comunes': 'gastos_comunes',
  'sodimac': 'mantencion_casa', 'easy': 'mantencion_casa',
  'construmart': 'mantencion_casa', 'ferreteria': 'mantencion_casa',
  'gasfiter': 'mantencion_casa', 'maestro': 'mantencion_casa',
  'reparacion': 'mantencion_casa', 'pintura': 'mantencion_casa',
  'ikea': 'hogar', 'homecenter': 'hogar', 'mueble': 'hogar',
  'casaideas': 'hogar', 'sillon': 'hogar', 'cama': 'hogar',
  'colchon': 'hogar', 'cortina': 'hogar', 'sabanas': 'hogar',
  'detergente': 'limpieza', 'limpieza': 'limpieza', 'cloro': 'limpieza',
  'confort': 'limpieza', 'jabon': 'limpieza', 'bolsas basura': 'limpieza',
  'esponja': 'limpieza', 'lavaloza': 'limpieza',
  // Alimentación
  'jumbo': 'supermercado', 'lider': 'supermercado', 'unimarc': 'supermercado',
  'tottus': 'supermercado', 'santa isabel': 'supermercado',
  'acuenta': 'supermercado', 'mayorista': 'supermercado',
  'alvi': 'supermercado', 'oxxo': 'supermercado', 'super': 'supermercado',
  'supermercado': 'supermercado', 'compras': 'supermercado',
  'bebida': 'supermercado', 'leche': 'supermercado',
  'almacen': 'supermercado', 'minimarket': 'supermercado',
  'feria': 'feria', 'verduleria': 'feria', 'verdura': 'feria',
  'fruta': 'feria', 'fruteria': 'feria', 'frutilla': 'feria', 'huevo': 'feria',
  'carne': 'feria', 'palta': 'feria', 'tomate': 'feria', 'manzana': 'feria',
  'platano': 'feria', 'pollo': 'feria', 'queso': 'feria', 'granel': 'feria', 'carniceria': 'feria', 'pescaderia': 'feria',
  'pan': 'panaderia', 'panaderia': 'panaderia', 'pasteleria': 'panaderia',
  'torta': 'panaderia', 'kuchen': 'panaderia', 'empanada': 'panaderia',
  'restaurant': 'comida', 'restoran': 'comida', 'almuerzo': 'comida',
  'cena': 'comida', 'sushi': 'comida', 'pizza': 'comida',
  'mcdonald': 'comida', 'burger': 'comida', 'kfc': 'comida',
  'doggis': 'comida', 'telepizza': 'comida', 'dominos': 'comida',
  'papa johns': 'comida', 'completo': 'comida', 'chorrillana': 'comida',
  'once': 'comida', 'handroll': 'comida', 'hot dog': 'comida',
  'anticucho': 'comida', 'churros': 'cafe', 'donas': 'cafe', 'donuts': 'cafe',
  'alfajor': 'cafe', 'cabritas': 'cafe', 'cuchufli': 'cafe', 'cuchifli': 'cafe', 'comida': 'comida', 'hamburguesa': 'comida',
  'tacos': 'comida', 'ramen': 'comida', 'picada': 'comida',
  'rappi': 'delivery', 'pedidosya': 'delivery', 'pedidos ya': 'delivery',
  'uber eats': 'delivery', 'ubereats': 'delivery', 'justo': 'delivery',
  'delivery': 'delivery',
  'starbucks': 'cafe', 'juan valdez': 'cafe', 'dunkin': 'cafe',
  'cafe': 'cafe', 'cafeteria': 'cafe', 'helado': 'cafe', 'snack': 'cafe',
  'galletas': 'cafe', 'dulces': 'cafe', 'chocolate': 'cafe',
  'botilleria': 'alcohol', 'cerveza': 'alcohol', 'vino': 'alcohol',
  'pisco': 'alcohol', 'ron': 'alcohol', 'whisky': 'alcohol',
  'copete': 'alcohol', 'chela': 'alcohol', 'espumante': 'alcohol',
  // Transporte
  'copec': 'bencina', 'shell': 'bencina', 'petrobras': 'bencina',
  'aramco': 'bencina', 'bencina': 'bencina', 'combustible': 'bencina',
  'nafta': 'bencina', 'diesel': 'bencina',
  'bip': 'transporte_publico', 'metro': 'transporte_publico',
  'micro': 'transporte_publico', 'red movilidad': 'transporte_publico',
  'bus': 'transporte_publico', 'tren': 'transporte_publico',
  'efe': 'transporte_publico', 'colectivo': 'transporte_publico',
  'uber': 'taxi', 'didi': 'taxi', 'cabify': 'taxi', 'taxi': 'taxi',
  'indrive': 'taxi', 'beat': 'taxi',
  'estacionamiento': 'estacionamiento', 'parking': 'estacionamiento',
  'tag': 'estacionamiento', 'peaje': 'estacionamiento',
  'autopista': 'estacionamiento', 'costanera': 'estacionamiento',
  'vespucio': 'estacionamiento', 'autopase': 'estacionamiento',
  'mecanico': 'auto', 'taller': 'auto', 'neumatico': 'auto',
  'revision tecnica': 'auto', 'permiso de circulacion': 'auto',
  'permiso circulacion': 'auto', 'soap': 'auto', 'lavado auto': 'auto',
  'cambio de aceite': 'auto', 'seguro auto': 'auto', 'auto': 'auto',
  // Salud
  'medico': 'consultas', 'doctor': 'consultas', 'consulta': 'consultas',
  'clinica': 'consultas', 'psicolog': 'consultas', 'kine': 'consultas',
  'nutricion': 'consultas', 'bono fonasa': 'consultas',
  'integramedica': 'consultas', 'redsalud': 'consultas', 'hospital': 'consultas',
  'cruz verde': 'farmacia', 'salcobrand': 'farmacia', 'ahumada': 'farmacia',
  'dr simi': 'farmacia', 'farmacia': 'farmacia', 'remedio': 'farmacia',
  'medicamento': 'farmacia', 'ibuprofeno': 'farmacia',
  'paracetamol': 'farmacia', 'enjuague': 'farmacia', 'vitamina': 'farmacia',
  'examen': 'examenes', 'laboratorio': 'examenes', 'ecografia': 'examenes',
  'radiografia': 'examenes', 'scanner': 'examenes',
  'dentista': 'dental', 'dental': 'dental', 'ortodoncia': 'dental',
  'isapre': 'seguro_salud', 'fonasa': 'seguro_salud', 'colmena': 'seguro_salud',
  'banmedica': 'seguro_salud', 'consalud': 'seguro_salud',
  'cruz blanca': 'seguro_salud', 'nueva masvida': 'seguro_salud',
  'seguro complementario': 'seguro_salud',
  // Belleza
  'peluqueria': 'peluqueria', 'corte de pelo': 'peluqueria',
  'barberia': 'peluqueria', 'corte pelo': 'peluqueria', 'tintura': 'peluqueria',
  'manicure': 'cosmeticos', 'maquillaje': 'cosmeticos',
  'preunic': 'cosmeticos', 'maicao': 'cosmeticos', 'sephora': 'cosmeticos',
  'crema': 'cosmeticos', 'shampoo': 'cosmeticos', 'perfume': 'cosmeticos',
  'depilacion': 'cosmeticos', 'cosmetico': 'cosmeticos',
  // Suscripciones
  'netflix': 'streaming', 'disney': 'streaming', 'hbo': 'streaming',
  'max': 'streaming', 'prime video': 'streaming', 'amazon prime': 'streaming',
  'paramount': 'streaming', 'star plus': 'streaming', 'crunchyroll': 'streaming',
  'apple tv': 'streaming', 'youtube premium': 'streaming',
  'spotify': 'musica', 'apple music': 'musica', 'deezer': 'musica',
  'tidal': 'musica',
  'icloud': 'apps', 'google one': 'apps', 'chatgpt': 'apps',
  'claude': 'apps', 'microsoft': 'apps', 'office': 'apps',
  'dropbox': 'apps', 'canva': 'apps', 'suscripcion': 'apps',
  'gimnasio': 'gimnasio', 'gym': 'gimnasio', 'smartfit': 'gimnasio',
  'smart fit': 'gimnasio', 'sportlife': 'gimnasio', 'pacific': 'gimnasio',
  'energy': 'gimnasio', 'crossfit': 'gimnasio', 'yoga': 'gimnasio',
  'pilates': 'gimnasio',
  // Entretención
  'bar': 'salidas', 'pub': 'salidas', 'disco': 'salidas', 'carrete': 'salidas',
  'salida': 'salidas', 'karaoke': 'salidas',
  'cine': 'cine', 'cinemark': 'cine', 'cineplanet': 'cine', 'hoyts': 'cine',
  'concierto': 'cine', 'teatro': 'cine', 'entradas': 'cine',
  'puntoticket': 'cine', 'ticketmaster': 'cine', 'museo': 'cine',
  'steam': 'juegos', 'playstation': 'juegos', 'nintendo': 'juegos',
  'xbox': 'juegos', 'juego': 'juegos',
  'futbol': 'deportes', 'padel': 'deportes', 'tenis': 'deportes',
  'cancha': 'deportes', 'piscina': 'deportes',
  // Viajes
  'latam': 'pasajes', 'sky': 'pasajes', 'jetsmart': 'pasajes',
  'pasaje': 'pasajes', 'vuelo': 'pasajes', 'avion': 'pasajes',
  'turbus': 'pasajes', 'pullman': 'pasajes',
  'hotel': 'alojamiento', 'airbnb': 'alojamiento', 'booking': 'alojamiento',
  'hostal': 'alojamiento', 'cabana': 'alojamiento', 'alojamiento': 'alojamiento',
  'camping': 'alojamiento',
  // Ropa
  'falabella': 'ropa', 'paris': 'ropa', 'ripley': 'ropa', 'hites': 'ropa',
  'h m': 'ropa', 'zara': 'ropa', 'adidas': 'ropa', 'nike': 'ropa',
  'ropa': 'ropa', 'zapatos': 'ropa', 'zapatillas': 'ropa',
  'polera': 'ropa', 'pantalon': 'ropa', 'chaqueta': 'ropa',
  'vestido': 'ropa', 'calcetines': 'ropa', 'shein': 'ropa',
  // Mascotas
  'veterinari': 'veterinario', 'vacuna': 'veterinario',
  'superzoo': 'comida_mascota', 'pet': 'comida_mascota',
  'alimento perro': 'comida_mascota', 'alimento gato': 'comida_mascota',
  'comida perro': 'comida_mascota', 'comida gato': 'comida_mascota',
  'arena gato': 'comida_mascota', 'perro': 'mascotas', 'gato': 'mascotas',
  'mascota': 'mascotas',
  // Regalos
  'regalo': 'regalos', 'cumpleanos': 'regalos', 'navidad': 'regalos',
  'aniversario': 'regalos', 'flores': 'regalos',
  // Educación
  'curso': 'cursos', 'udemy': 'cursos', 'coursera': 'cursos',
  'matricula': 'cursos', 'colegiatura': 'cursos', 'mensualidad': 'cursos',
  'universidad': 'cursos', 'diplomado': 'cursos', 'colegio': 'educacion',
  'libro': 'libros', 'libreria': 'libros', 'buscalibre': 'libros',
  'antartica': 'libros',
  // Otros
  'pc factory': 'electronica', 'pcfactory': 'electronica',
  'samsung': 'electronica', 'apple': 'electronica', 'iphone': 'electronica',
  'notebook': 'electronica', 'audifonos': 'electronica', 'cargador': 'electronica',
  'seguro': 'seguros',
};

/// Palabras para ingresos (finanzas personales).
const incomeKeywords = <String, String>{
  'sueldo': 'sueldo', 'remuneracion': 'sueldo', 'liquidacion': 'sueldo',
  'salario': 'sueldo', 'honorario': 'sueldo',
  'bono': 'bonos', 'aguinaldo': 'bonos', 'gratificacion': 'bonos',
  'extra': 'bonos', 'horas extra': 'bonos',
  'venta': 'ventas', 'vendi': 'ventas',
  'reembolso': 'reembolsos', 'devolucion': 'reembolsos',
};

/// Posición de la primera palabra donde coincide [kw] (-1 si no está).
int _matchAt(List<String> words, String kw) {
  final kws = kw.split(' ');
  for (var i = 0; i + kws.length <= words.length; i++) {
    var ok = true;
    for (var j = 0; j < kws.length; j++) {
      final w = words[i + j];
      final k = kws[j];
      // Palabras cortas deben coincidir exactas o en plural ("tv", "pan", "tren").
      final hit = k.length <= 4
          ? (w == k || w == '${k}s' || w == '${k}es')
          : w.startsWith(k);
      if (!hit) {
        ok = false;
        break;
      }
    }
    if (ok) return i;
  }
  return -1;
}

/// Categoría sugerida para [desc], o null si no hay una buena.
/// [memory]: descripción normalizada -> categoría, del grupo.
/// [valid]: ids de categorías que se pueden usar.
String? suggestCategory(String desc, Map<String, String> memory,
    {required bool Function(String id) valid, bool income = false}) {
  final key = memoryKey(desc);
  if (key.isEmpty) return null;

  // 1. La misma descripción ya se usó antes.
  final exact = memory[key];
  if (exact != null && valid(exact)) return exact;

  final words = key.split(' ');
  final content = words.where((w) => w.length >= 3 && !_stop.contains(w)).toList();

  // 2. Palabras que en la memoria siempre fueron a la misma categoría.
  String? fromWords;
  var wordVotes = 0;
  if (content.isNotEmpty) {
    final votes = <String, int>{};
    for (final w in content) {
      String? only;
      var n = 0;
      var mixed = false;
      memory.forEach((k, cat) {
        if (mixed || !valid(cat)) return;
        if (k.split(' ').contains(w)) {
          if (only != null && only != cat) mixed = true;
          only = cat;
          n++;
        }
      });
      if (!mixed && only != null) votes[only!] = (votes[only!] ?? 0) + n;
    }
    if (votes.isNotEmpty) {
      final best = votes.entries.reduce((a, b) => b.value > a.value ? b : a);
      fromWords = best.key;
      wordVotes = best.value;
    }
  }
  // Si la palabra se usó varias veces, confiamos en ella.
  if (fromWords != null && wordVotes >= 2) return fromWords;

  // 3. Diccionario base: gana la palabra que aparece primero (y, si empatan,
  //    la frase más larga). "Pan y queso" -> Panadería.
  final dict = income ? incomeKeywords : baseKeywords;
  String? found;
  var bestPos = 1 << 30;
  var bestLen = 0;
  dict.forEach((kw, cat) {
    if (!valid(cat)) return;
    final pos = _matchAt(words, kw);
    if (pos < 0) return;
    if (pos < bestPos || (pos == bestPos && kw.length > bestLen)) {
      found = cat;
      bestPos = pos;
      bestLen = kw.length;
    }
  });
  return found ?? fromWords;
}

/// Arma la memoria desde una lista de movimientos (el más reciente gana).
Map<String, String> buildCatMemory(Iterable<Map<String, dynamic>> expenses) {
  final list = expenses
      .where((e) =>
          (e['type'] ?? 'expense') != 'payment' &&
          e['category'] is String &&
          e['category'] != 'otros' &&
          e['description'] is String)
      .toList()
    ..sort((a, b) => _millis(a['date']).compareTo(_millis(b['date'])));
  final out = <String, String>{};
  for (final e in list) {
    final k = memoryKey(e['description'] as String);
    if (k.isEmpty) continue;
    out.remove(k); // para que quede al final (más reciente)
    out[k] = e['category'] as String;
  }
  // Solo las más recientes si hay demasiadas.
  if (out.length > catMemoryMax) {
    final keep = out.entries.skip(out.length - catMemoryMax);
    return Map.fromEntries(keep);
  }
  return out;
}

int _millis(Object? v) {
  if (v is DateTime) return v.millisecondsSinceEpoch;
  try {
    return ((v as dynamic).toDate() as DateTime).millisecondsSinceEpoch;
  } catch (_) {
    return 0;
  }
}
