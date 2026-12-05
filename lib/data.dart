import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'categories.dart';
import 'stats.dart';
import 'suggest.dart';

final _db = FirebaseFirestore.instance;
User get me => FirebaseAuth.instance.currentUser!;
String get myEmail => (me.email ?? '').toLowerCase();

class Member {
  final String uid;
  final String name;
  final String email;
  final String? photo;
  const Member(this.uid, this.name, this.email, [this.photo]);
}

class Group {
  final String id;
  final String name;
  final List<String> members;
  final List<String> invites;
  final Map<String, Member> info;
  final String createdBy;
  final String currency;

  /// Espacio de finanzas personales: solo lo ve su dueño.
  final bool personal;
  final List<Category> customCategories;

  /// Presupuesto mensual por familia de categorías (id familia -> monto).
  final Map<String, int> budgets;

  /// Totales guardados (ver stats.dart).
  final Map<String, int> balances;
  final GroupStats stats;
  final int statsVersion;

  /// Descripción normalizada -> categoría usada (ver suggest.dart).
  final Map<String, String> catMemory;

  /// Apariencia del grupo.
  final String? icon;
  final int? color;

  Group.fromDoc(DocumentSnapshot<Map<String, dynamic>> d)
      : id = d.id,
        name = d.data()?['name'] ?? '',
        members = List<String>.from(d.data()?['members'] ?? const []),
        invites = List<String>.from(d.data()?['invites'] ?? const []),
        createdBy = d.data()?['createdBy'] ?? '',
        currency = d.data()?['currency'] ?? 'CLP',
        personal = d.data()?['personal'] == true,
        balances = Map<String, dynamic>.from(d.data()?['balances'] ?? const {})
            .map((k, v) => MapEntry(k, (v as num).toInt())),
        stats = GroupStats(Map<String, dynamic>.from(d.data()?['stats'] ?? const {})),
        statsVersion = (d.data()?['statsVersion'] as num?)?.toInt() ?? 0,
        catMemory = Map<String, dynamic>.from(d.data()?['catMemory'] ?? const {})
            .map((k, v) => MapEntry(k, v.toString())),
        icon = d.data()?['icon'] as String?,
        color = (d.data()?['color'] as num?)?.toInt(),
        budgets = Map<String, dynamic>.from(d.data()?['budgets'] ?? const {})
            .map((k, v) => MapEntry(k, (v as num).toInt())),
        customCategories = [
          for (final m in List.from(d.data()?['customCategories'] ?? const []))
            customCategory(Map<String, dynamic>.from(m as Map)),
        ],
        info = {
          for (final e in Map<String, dynamic>.from(
                  d.data()?['memberInfo'] ?? const {})
              .entries)
            e.key: Member(e.key, (e.value as Map)['name'] ?? '',
                (e.value as Map)['email'] ?? '', (e.value as Map)['photo'] as String?),
        };

  /// Nombre para mostrar: "Tú" para el usuario actual.
  String nameOf(String uid, {bool youAsTu = true}) {
    if (youAsTu && uid == me.uid) return 'Tú';
    final m = info[uid];
    if (m == null) return 'Ex-miembro';
    return m.name.isNotEmpty ? m.name.split(' ').first : m.email;
  }
}

class Expense {
  final String id;
  final String description;
  final int amount;
  final String paidBy;
  final Map<String, int> splits;
  final String splitMode; // equal | percent | exact
  final Map<String, double> percents;
  final String category;
  final DateTime date;
  final String type; // expense | payment | income
  final String notes;
  final String? createdBy;
  final String? updatedBy;
  final DateTime? updatedAt;
  final String? recurringId;
  final Map<String, dynamic> raw;

  Expense.fromDoc(DocumentSnapshot<Map<String, dynamic>> d)
      : id = d.id,
        raw = d.data()!,
        description = d.data()!['description'] ?? '',
        amount = (d.data()!['amount'] as num).toInt(),
        paidBy = d.data()!['paidBy'],
        splits = Map<String, dynamic>.from(d.data()!['splits'])
            .map((k, v) => MapEntry(k, (v as num).toInt())),
        splitMode = d.data()!['splitMode'] ?? 'equal',
        percents = Map<String, dynamic>.from(d.data()!['percents'] ?? const {})
            .map((k, v) => MapEntry(k, (v as num).toDouble())),
        category = d.data()!['category'] ?? 'otros',
        type = d.data()!['type'] ?? 'expense',
        notes = d.data()!['notes'] as String? ?? '',
        createdBy = d.data()!['createdBy'] as String?,
        updatedBy = d.data()!['updatedBy'] as String?,
        updatedAt = (d.data()!['updatedAt'] as Timestamp?)?.toDate(),
        recurringId = d.data()!['recurringId'] as String?,
        date = (d.data()!['date'] as Timestamp?)?.toDate() ?? DateTime.now();

  bool get isPersonal => splits.length == 1 && splits.containsKey(paidBy);
  bool get isIncome => type == 'income';
  bool get isPayment => type == 'payment';
  bool get isExpense => type == 'expense';
}

/// Gasto que se repite cada mes.
class Recurring {
  final String id;
  final Map<String, dynamic> template; // campos del gasto a crear
  final int day; // 1..28
  final bool active;
  final String? lastMonth; // monthKey del último creado
  Recurring.fromDoc(DocumentSnapshot<Map<String, dynamic>> d)
      : id = d.id,
        template = Map<String, dynamic>.from(d.data()!['template'] as Map),
        day = (d.data()!['day'] as num?)?.toInt() ?? 1,
        active = d.data()!['active'] != false,
        lastMonth = d.data()!['lastMonth'] as String?;
  String get description => template['description'] as String? ?? '';
  int get amount => (template['amount'] as num?)?.toInt() ?? 0;
}

/// Una entrada del registro de actividad.
class Activity {
  final String id;
  final String groupId;
  final String who;
  final String action; // crea | edita | borra | restaura | importa
  final String text;
  final int amount;
  final DateTime at;
  Activity.fromDoc(this.groupId, DocumentSnapshot<Map<String, dynamic>> d)
      : id = d.id,
        who = d.data()!['who'] as String? ?? '',
        action = d.data()!['action'] as String? ?? '',
        text = d.data()!['text'] as String? ?? '',
        amount = (d.data()!['amount'] as num?)?.toInt() ?? 0,
        at = (d.data()!['at'] as Timestamp?)?.toDate() ?? DateTime.now();
}

class Repo {
  static CollectionReference<Map<String, dynamic>> get groups =>
      _db.collection('groups');
  static CollectionReference<Map<String, dynamic>> expenses(String gid) =>
      groups.doc(gid).collection('expenses');
  static CollectionReference<Map<String, dynamic>> recurringCol(String gid) =>
      groups.doc(gid).collection('recurring');
  static CollectionReference<Map<String, dynamic>> activityCol(String gid) =>
      groups.doc(gid).collection('activity');

  static Map<String, dynamic> _myInfo() => {
        'name': me.displayName ?? '',
        'email': myEmail,
        if (me.photoURL != null) 'photo': me.photoURL,
      };

  static Future<void> saveProfile() => _db.collection('users').doc(me.uid).set(
      {..._myInfo(), 'updatedAt': FieldValue.serverTimestamp()},
      SetOptions(merge: true));

  static Stream<List<Group>> myGroups() => groups
      .where('members', arrayContains: me.uid)
      .snapshots()
      .map((s) => s.docs.map(Group.fromDoc).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())));

  static Stream<List<Group>> myInvites() => groups
      .where('invites', arrayContains: myEmail)
      .snapshots()
      .map((s) => s.docs.map(Group.fromDoc).toList());

  static Stream<Group> group(String gid) =>
      groups.doc(gid).snapshots().map(Group.fromDoc);

  /// Los últimos [limit] movimientos (la lista se carga por partes).
  static Stream<List<Expense>> groupExpenses(String gid, {int limit = 60}) =>
      expenses(gid)
          .orderBy('date', descending: true)
          .limit(limit)
          .snapshots()
          .map((s) => s.docs.map(Expense.fromDoc).toList());

  /// Movimientos entre dos meses (inclusive), para el detalle de gráficos.
  static Future<List<Expense>> expensesInRange(
      String gid, DateTime fromMonth, DateTime toMonth) async {
    final s = await expenses(gid)
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(fromMonth))
        .where('date',
            isLessThan: Timestamp.fromDate(DateTime(toMonth.year, toMonth.month + 1)))
        .get();
    return s.docs.map(Expense.fromDoc).toList();
  }

  // Las escrituras no se esperan (await) a propósito: con modo sin conexión
  // Firestore las guarda localmente y las sube cuando vuelve la señal.

  static Map<String, dynamic> _newGroupFields() => {
        'balances': <String, dynamic>{},
        'stats': <String, dynamic>{},
        'statsVersion': statsVersion,
        'createdBy': me.uid,
        'currency': 'CLP',
        'createdAt': FieldValue.serverTimestamp(),
      };

  static String createGroup(String name, List<String> inviteEmails,
      {String? icon, int? color}) {
    final ref = groups.doc();
    ref.set({
      ..._newGroupFields(),
      'name': name,
      'members': [me.uid],
      'memberInfo': {me.uid: _myInfo()},
      'invites': inviteEmails.map((e) => e.trim().toLowerCase()).toList(),
      'icon': ?icon,
      'color': ?color,
    });
    return ref.id;
  }

  /// Crea un espacio de finanzas personales (solo su dueño es miembro).
  static String createPersonal({String name = 'Mis finanzas', String? icon, int? color}) {
    final ref = groups.doc();
    ref.set({
      ..._newGroupFields(),
      'name': name,
      'personal': true,
      'members': [me.uid],
      'memberInfo': {me.uid: _myInfo()},
      'invites': <String>[],
      'icon': ?icon,
      'color': ?color,
    });
    return ref.id;
  }

  static void setAppearance(String gid, String? icon, int? color) =>
      groups.doc(gid).update({
        'icon': icon ?? FieldValue.delete(),
        'color': color ?? FieldValue.delete(),
      });

  static String addCategory(String gid, String name, String icon,
      {String? parent}) {
    final id = 'c_${DateTime.now().millisecondsSinceEpoch}';
    groups.doc(gid).update({
      'customCategories': FieldValue.arrayUnion([
        {'id': id, 'name': name, 'icon': icon, 'parent': ?parent}
      ]),
    });
    return id;
  }

  static void removeCategory(String gid, Category c) {
    groups.doc(gid).update({
      'customCategories': FieldValue.arrayRemove([
        {'id': c.id, 'name': c.name, 'icon': c.iconKey, 'parent': ?c.parent}
      ]),
    });
  }

  static Future<void> acceptInvite(Group g) => groups.doc(g.id).update({
        'members': FieldValue.arrayUnion([me.uid]),
        'invites': FieldValue.arrayRemove([myEmail]),
        'memberInfo.${me.uid}': _myInfo(),
      });

  static Future<void> declineInvite(Group g) => groups.doc(g.id).update({
        'invites': FieldValue.arrayRemove([myEmail]),
      });

  static void addInvite(String gid, String email) => groups.doc(gid).update({
        'invites': FieldValue.arrayUnion([email.trim().toLowerCase()]),
      });

  static void removeInvite(String gid, String email) =>
      groups.doc(gid).update({
        'invites': FieldValue.arrayRemove([email]),
      });

  static void setBudget(String gid, String familyId, int? amount) =>
      groups.doc(gid).update({
        'budgets.$familyId':
            amount == null || amount <= 0 ? FieldValue.delete() : amount,
      });

  static void renameGroup(String gid, String name) =>
      groups.doc(gid).update({'name': name});

  // ---------- Gastos (con totales y actividad en la misma escritura) ----------

  static Map<String, Object> _increments(Map<String, int> eff) =>
      eff.map((k, v) => MapEntry(k, FieldValue.increment(v)));

  static void _logActivity(WriteBatch b, String gid, String action,
      Map<String, dynamic> data) {
    b.set(activityCol(gid).doc(), {
      'who': me.uid,
      'action': action,
      'text': data['type'] == 'payment'
          ? 'Pago'
          : (data['description'] as String? ?? ''),
      'amount': data['amount'],
      'at': FieldValue.serverTimestamp(),
    });
  }

  /// Recuerda la categoría usada para cada descripción (para sugerirla).
  static void _remember(WriteBatch b, String gid, List<Map<String, dynamic>> items) {
    final mem = buildCatMemory(items);
    if (mem.isEmpty) return;
    b.update(groups.doc(gid), <Object, Object?>{
      for (final e in mem.entries) FieldPath(['catMemory', e.key]): e.value,
    });
  }

  /// Crea ([old] == null) o edita un movimiento.
  static void saveExpense(String gid, Expense? old, Map<String, dynamic> data) {
    final b = _db.batch();
    late final Map<String, dynamic> full;
    if (old == null) {
      full = {
        ...data,
        'createdBy': me.uid,
        'createdAt': FieldValue.serverTimestamp(),
      };
      b.set(expenses(gid).doc(), full);
    } else {
      full = {
        ...old.raw,
        ...data,
        'updatedBy': me.uid,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      // set() completo reemplaza también el mapa splits.
      b.set(expenses(gid).doc(old.id), full);
    }
    final eff = diffEffects(effectOf(full), effectOf(old?.raw));
    if (eff.isNotEmpty) b.update(groups.doc(gid), _increments(eff));
    _remember(b, gid, [full]);
    _logActivity(b, gid, old == null ? 'crea' : 'edita', full);
    b.commit();
  }

  static void deleteExpense(String gid, Expense e) {
    final b = _db.batch();
    b.delete(expenses(gid).doc(e.id));
    final eff = diffEffects({}, effectOf(e.raw));
    if (eff.isNotEmpty) b.update(groups.doc(gid), _increments(eff));
    _logActivity(b, gid, 'borra', e.raw);
    b.commit();
  }

  /// Deshace un borrado: vuelve a crear el movimiento con el mismo id.
  static void restoreExpense(String gid, Expense e) {
    final b = _db.batch();
    b.set(expenses(gid).doc(e.id), e.raw);
    final eff = effectOf(e.raw);
    if (eff.isNotEmpty) b.update(groups.doc(gid), _increments(eff));
    _logActivity(b, gid, 'restaura', e.raw);
    b.commit();
  }

  /// Registra un pago de [from] a [to] para saldar deudas.
  static void savePayment(
      String gid, String from, String to, int amount, DateTime date) {
    saveExpense(gid, null, {
      'type': 'payment',
      'description': 'Pago',
      'amount': amount,
      'paidBy': from,
      'splits': {to: amount},
      'splitMode': 'exact',
      'percents': <String, double>{},
      'category': 'pago',
      'notes': '',
      'date': Timestamp.fromDate(DateTime(date.year, date.month, date.day, 12)),
    });
  }

  /// Claves de filas ya importadas en este grupo.
  static Future<Set<String>> importedKeys(String gid) async {
    final s = await expenses(gid).get();
    return {
      for (final d in s.docs)
        if (d.data()['importKey'] is String) d.data()['importKey'] as String
    };
  }

  /// Escribe muchos movimientos en lotes (Firestore permite 500 por lote).
  static Future<void> bulkAdd(
      String gid, List<Map<String, dynamic>> items, {String source = 'archivo'}) async {
    for (var i = 0; i < items.length; i += 400) {
      final b = _db.batch();
      final chunk = items.skip(i).take(400).toList();
      for (final it in chunk) {
        b.set(expenses(gid).doc(), {
          ...it,
          'createdBy': me.uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      final eff = sumEffects(chunk.map(effectOf));
      if (eff.isNotEmpty) b.update(groups.doc(gid), _increments(eff));
      _remember(b, gid, chunk);
      await b.commit();
    }
    final b = _db.batch();
    b.set(activityCol(gid).doc(), {
      'who': me.uid,
      'action': 'importa',
      'text': '${items.length} movimientos desde $source',
      'amount': 0,
      'at': FieldValue.serverTimestamp(),
    });
    await b.commit();
  }

  /// Recalcula saldos y totales leyendo todos los movimientos una vez.
  static Future<void> rebuildStats(String gid) async {
    final s = await expenses(gid).get();
    final r = buildAll(s.docs.map((d) => d.data()));
    await groups.doc(gid).update({
      'balances': r.balances,
      'stats': r.stats,
      'catMemory': buildCatMemory(s.docs.map((d) => d.data())),
      'statsVersion': statsVersion,
    });
  }

  /// Cambia la categoría de gastos ya importados (por su importKey).
  /// Devuelve cuántos cambió.
  static Future<int> recategorize(String gid, Map<String, String> byKey) async {
    final s = await expenses(gid).get();
    final changes = <DocumentReference, String>{};
    for (final d in s.docs) {
      final k = d.data()['importKey'];
      if (k is String && byKey.containsKey(k) && d.data()['type'] == 'expense') {
        final cat = byKey[k]!;
        if (d.data()['category'] != cat) changes[d.reference] = cat;
      }
    }
    final refs = changes.keys.toList();
    for (var i = 0; i < refs.length; i += 400) {
      final batch = _db.batch();
      for (final r in refs.skip(i).take(400)) {
        batch.update(r, {'category': changes[r]});
      }
      await batch.commit();
    }
    if (refs.isNotEmpty) await rebuildStats(gid);
    return refs.length;
  }

  static Future<List<Expense>> allExpenses(String gid) async {
    final s = await expenses(gid).orderBy('date').get();
    return s.docs.map(Expense.fromDoc).toList();
  }

  // ---------- Gastos recurrentes ----------

  static Stream<List<Recurring>> recurring(String gid) => recurringCol(gid)
      .snapshots()
      .map((s) => s.docs.map(Recurring.fromDoc).toList());

  static void saveRecurring(String gid, String? id, Map<String, dynamic> template,
      int day, {String? startMonth}) {
    final ref = id == null ? recurringCol(gid).doc() : recurringCol(gid).doc(id);
    ref.set({
      'template': template,
      'day': day.clamp(1, 28),
      'active': true,
      'lastMonth': ?startMonth,
      'createdBy': me.uid,
    }, SetOptions(merge: true));
  }

  static void setRecurringActive(String gid, String id, bool active) =>
      recurringCol(gid).doc(id).update({'active': active});

  static void deleteRecurring(String gid, String id) =>
      recurringCol(gid).doc(id).delete();

  /// Crea los gastos recurrentes que tocan (hasta hoy). Usa un id fijo por
  /// mes ("rec_ID_MES") dentro de una transacción para que nunca se dupliquen
  /// aunque los dos abran la app al mismo tiempo.
  static Future<int> runRecurring(String gid) async {
    final now = DateTime.now();
    final list = await recurringCol(gid).get();
    var created = 0;
    for (final d in list.docs) {
      final r = Recurring.fromDoc(d);
      if (!r.active) continue;
      // Meses pendientes: desde el siguiente a lastMonth hasta el actual.
      var m = r.lastMonth == null
          ? DateTime(now.year, now.month)
          : DateTime(monthFromKey(r.lastMonth!).year, monthFromKey(r.lastMonth!).month + 1);
      for (var guard = 0; guard < 24 && !m.isAfter(DateTime(now.year, now.month)); guard++) {
        final due = DateTime(m.year, m.month, r.day);
        if (due.isAfter(now)) break;
        final mk = monthKey(m);
        final expRef = expenses(gid).doc('rec_${r.id}_$mk');
        final ok = await _db.runTransaction<bool>((tx) async {
          final rec = await tx.get(recurringCol(gid).doc(r.id));
          final exp = await tx.get(expRef);
          final last = rec.data()?['lastMonth'] as String?;
          if (exp.exists || (last != null && last.compareTo(mk) >= 0)) return false;
          final data = {
            ...r.template,
            'date': Timestamp.fromDate(DateTime(m.year, m.month, r.day, 12)),
            'recurringId': r.id,
            'createdBy': me.uid,
            'createdAt': FieldValue.serverTimestamp(),
          };
          tx.set(expRef, data);
          tx.update(recurringCol(gid).doc(r.id), {'lastMonth': mk});
          final eff = effectOf(data);
          if (eff.isNotEmpty) tx.update(groups.doc(gid), _increments(eff));
          tx.set(activityCol(gid).doc(), {
            'who': me.uid,
            'action': 'recurrente',
            'text': r.description,
            'amount': r.amount,
            'at': FieldValue.serverTimestamp(),
          });
          return true;
        });
        if (ok) created++;
        m = DateTime(m.year, m.month + 1);
      }
    }
    return created;
  }

  // ---------- Actividad ----------

  static Stream<List<Activity>> activity(String gid, {int limit = 40}) =>
      activityCol(gid)
          .orderBy('at', descending: true)
          .limit(limit)
          .snapshots()
          .map((s) => s.docs.map((d) => Activity.fromDoc(gid, d)).toList());

  static Future<void> markActivitySeen() => _db
      .collection('users')
      .doc(me.uid)
      .set({'activitySeenAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));

  static Stream<DateTime?> activitySeenAt() => _db
      .collection('users')
      .doc(me.uid)
      .snapshots()
      .map((d) => (d.data()?['activitySeenAt'] as Timestamp?)?.toDate());

  // ---------- Versión de la app ----------

  /// Registra la versión instalada si es la más nueva conocida y devuelve la
  /// más nueva que alguien del proyecto ya instaló.
  static Future<int> checkLatestBuild(int mine) async {
    final ref = _db.collection('config').doc('app');
    final d = await ref.get();
    final latest = (d.data()?['latestBuild'] as num?)?.toInt() ?? 0;
    if (mine > latest) {
      await ref.set({'latestBuild': mine, 'at': FieldValue.serverTimestamp()});
      return mine;
    }
    return latest;
  }
}
