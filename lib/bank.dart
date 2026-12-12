import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Un aviso de compra del banco (CMR) que espera confirmación.
/// Vive solo en el teléfono (lo guarda la parte Android) hasta confirmarlo o descartarlo.
class BankItem {
  final String id;
  final int amount;
  final String merchant;
  final String card;
  final DateTime postedAt;
  final String title;
  final String text;

  BankItem.fromJson(Map<String, dynamic> m)
      : id = m['id'] as String,
        amount = (m['amount'] as num).toInt(),
        merchant = m['merchant'] as String? ?? '',
        card = m['card'] as String? ?? '',
        postedAt = DateTime.fromMillisecondsSinceEpoch((m['postedAt'] as num).toInt()),
        title = m['title'] as String? ?? '',
        text = m['text'] as String? ?? '';

  /// Nota que queda en el gasto al confirmarlo.
  String get note => card.isEmpty ? 'Aviso CMR' : 'Aviso CMR terminada en $card';
}

class BankStatus {
  final bool access; // "Acceso a notificaciones" concedido
  final bool enabled; // opción activada en la app
  final bool canNotify; // puede mostrar notificaciones (Android 13+)
  final int sdk;
  const BankStatus(this.access, this.enabled, this.canNotify, this.sdk);
  bool get working => access && enabled;
}

/// Puente con la parte Android que lee los avisos del banco.
class Bank {
  static const _ch = MethodChannel('cl.appgastos/bank');

  /// Solo existe en la app Android (no en la web).
  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static final pending = ValueNotifier<List<BankItem>>(const []);

  /// Se dispara al tocar la notificación "Nuevo gasto pendiente".
  static final openRequests = StreamController<void>.broadcast();

  static bool _init = false;

  static void init() {
    if (!supported || _init) return;
    _init = true;
    _ch.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'changed':
          await refresh();
        case 'open':
          await refresh();
          openRequests.add(null);
      }
      return null;
    });
    refresh();
  }

  static Future<void> refresh() async {
    if (!supported) return;
    try {
      final raw = await _ch.invokeMethod<String>('pending') ?? '[]';
      pending.value = parseItems(raw);
    } catch (_) {}
  }

  static List<BankItem> parseItems(String raw) {
    final list = [
      for (final m in jsonDecode(raw) as List) BankItem.fromJson(Map<String, dynamic>.from(m as Map)),
    ];
    list.sort((a, b) => b.postedAt.compareTo(a.postedAt));
    return list;
  }

  static Future<BankStatus> status() async {
    final m = Map<String, dynamic>.from(await _ch.invokeMethod<Map>('status') ?? const {});
    return BankStatus(m['access'] == true, m['enabled'] == true, m['canNotify'] == true,
        (m['sdk'] as num?)?.toInt() ?? 0);
  }

  static Future<void> setEnabled(bool on) => _ch.invokeMethod('setEnabled', {'on': on});
  static Future<void> openAccessSettings() => _ch.invokeMethod('openAccessSettings');
  static Future<void> openAppSettings() => _ch.invokeMethod('openAppSettings');
  static Future<void> requestNotify() => _ch.invokeMethod('requestNotify');

  /// ¿Se abrió la app tocando la notificación? (solo responde true una vez)
  static Future<bool> takeOpenRequest() async {
    if (!supported) return false;
    try {
      return await _ch.invokeMethod<bool>('takeOpenRequest') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _setStatus(String id, String status) async {
    await _ch.invokeMethod('setStatus', {'id': id, 'status': status});
    await refresh();
  }

  static Future<void> confirmed(BankItem i) => _setStatus(i.id, 'done');
  static Future<void> discard(BankItem i) => _setStatus(i.id, 'discarded');
  static Future<void> restore(BankItem i) => _setStatus(i.id, 'pending');

  /// Crea un aviso de ejemplo, como si hubiera llegado del banco.
  static Future<bool> test() async {
    final ok = await _ch.invokeMethod<bool>('test', {
          'title': r'Compraste $4.180 en TUU VERDULERIA (EJEMPLO)',
          'text': 'Con tu CMR Mastercard Clásica terminada en 0000. Si no la realizaste tú, revisa tu app.',
        }) ??
        false;
    await refresh();
    return ok;
  }
}
