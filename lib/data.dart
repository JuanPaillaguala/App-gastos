import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'categories.dart';

final _db = FirebaseFirestore.instance;
User get me => FirebaseAuth.instance.currentUser!;
String get myEmail => (me.email ?? '').toLowerCase();

class Member {
  final String uid;
  final String name;
  final String email;
  const Member(this.uid, this.name, this.email);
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

  Group.fromDoc(DocumentSnapshot<Map<String, dynamic>> d)
      : id = d.id,
        name = d.data()?['name'] ?? '',
        members = List<String>.from(d.data()?['members'] ?? const []),
        invites = List<String>.from(d.data()?['invites'] ?? const []),
        createdBy = d.data()?['createdBy'] ?? '',
        currency = d.data()?['currency'] ?? 'CLP',
        personal = d.data()?['personal'] == true,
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
                (e.value as Map)['email'] ?? ''),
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
        date = (d.data()!['date'] as Timestamp?)?.toDate() ?? DateTime.now();

  bool get isPersonal => splits.length == 1 && splits.containsKey(paidBy);
  bool get isIncome => type == 'income';
  bool get isPayment => type == 'payment';
  bool get isExpense => type == 'expense';
}

class Repo {
  static CollectionReference<Map<String, dynamic>> get groups =>
      _db.collection('groups');
  static CollectionReference<Map<String, dynamic>> expenses(String gid) =>
      groups.doc(gid).collection('expenses');

  static Map<String, dynamic> _myInfo() =>
      {'name': me.displayName ?? '', 'email': myEmail};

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

  static Stream<List<Expense>> groupExpenses(String gid) => expenses(gid)
      .orderBy('date', descending: true)
      .snapshots()
      .map((s) => s.docs.map(Expense.fromDoc).toList());

  // Las escrituras no se esperan (await) a propósito: con modo sin conexión
  // Firestore las guarda localmente y las sube cuando vuelve la señal.

  static String createGroup(String name, List<String> inviteEmails) {
    final ref = groups.doc();
    ref.set({
      'name': name,
      'members': [me.uid],
      'memberInfo': {me.uid: _myInfo()},
      'invites': inviteEmails.map((e) => e.trim().toLowerCase()).toList(),
      'createdBy': me.uid,
      'currency': 'CLP',
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  /// Crea el espacio de finanzas personales del usuario (solo él es miembro).
  static String createPersonal({String name = 'Mis finanzas'}) {
    final ref = groups.doc();
    ref.set({
      'name': name,
      'personal': true,
      'members': [me.uid],
      'memberInfo': {me.uid: _myInfo()},
      'invites': <String>[],
      'createdBy': me.uid,
      'currency': 'CLP',
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  static String addCategory(String gid, String name, String icon,
      {String? parent}) {
    final id = 'c_${DateTime.now().millisecondsSinceEpoch}';
    groups.doc(gid).update({
      'customCategories': FieldValue.arrayUnion([
        {'id': id, 'name': name, 'icon': icon, if (parent != null) 'parent': parent}
      ]),
    });
    return id;
  }

  static void removeCategory(String gid, Category c) {
    groups.doc(gid).update({
      'customCategories': FieldValue.arrayRemove([
        {'id': c.id, 'name': c.name, 'icon': c.iconKey, if (c.parent != null) 'parent': c.parent}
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

  static void saveExpense(String gid, String? id, Map<String, dynamic> data) {
    if (id == null) {
      expenses(gid).add({
        ...data,
        'createdBy': me.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else {
      // update() reemplaza cada campo completo (incluido el mapa splits).
      expenses(gid).doc(id).update({
        ...data,
        'updatedBy': me.uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  static void deleteExpense(String gid, String id) =>
      expenses(gid).doc(id).delete();

  /// Registra un pago de [from] a [to] para saldar deudas.
  static void savePayment(
      String gid, String from, String to, int amount, DateTime date) {
    expenses(gid).add({
      'type': 'payment',
      'description': 'Pago',
      'amount': amount,
      'paidBy': from,
      'splits': {to: amount},
      'splitMode': 'exact',
      'percents': <String, double>{},
      'category': 'pago',
      'date': Timestamp.fromDate(DateTime(date.year, date.month, date.day, 12)),
      'createdBy': me.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Claves de filas ya importadas desde Splitwise en este grupo.
  static Future<Set<String>> importedKeys(String gid) async {
    final s = await expenses(gid).get();
    return {
      for (final d in s.docs)
        if (d.data()['importKey'] is String) d.data()['importKey'] as String
    };
  }

  /// Escribe muchos gastos en lotes (Firestore permite 500 por lote).
  static Future<void> bulkAdd(
      String gid, List<Map<String, dynamic>> items) async {
    for (var i = 0; i < items.length; i += 400) {
      final batch = _db.batch();
      for (final it in items.skip(i).take(400)) {
        batch.set(expenses(gid).doc(), {
          ...it,
          'createdBy': me.uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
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
    return refs.length;
  }

  static Future<List<Expense>> allExpenses(String gid) async {
    final s = await expenses(gid).orderBy('date').get();
    return s.docs.map(Expense.fromDoc).toList();
  }
}
