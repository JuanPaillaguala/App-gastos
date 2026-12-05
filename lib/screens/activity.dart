import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../format.dart';
import '../group_style.dart';

/// Junta la actividad reciente de todos los grupos y cuenta las novedades.
class ActivityHub extends ChangeNotifier {
  final _subs = <String, StreamSubscription>{};
  final _byGroup = <String, List<Activity>>{};
  StreamSubscription? _seenSub;
  DateTime? seenAt;
  Map<String, Group> groups = {};

  ActivityHub() {
    _seenSub = Repo.activitySeenAt().listen((d) {
      seenAt = d;
      notifyListeners();
    });
  }

  void setGroups(List<Group> list) {
    groups = {for (final g in list) g.id: g};
    for (final id in _subs.keys.toList()) {
      if (!groups.containsKey(id)) {
        _subs.remove(id)?.cancel();
        _byGroup.remove(id);
      }
    }
    for (final g in list) {
      _subs.putIfAbsent(
          g.id,
          () => Repo.activity(g.id).listen((a) {
                _byGroup[g.id] = a;
                notifyListeners();
              }, onError: (_) {}));
    }
  }

  List<Activity> get all =>
      _byGroup.values.expand((l) => l).toList()..sort((a, b) => b.at.compareTo(a.at));

  bool isNew(Activity a) =>
      a.who != me.uid && (seenAt == null || a.at.isAfter(seenAt!));

  int get unread => all.where(isNew).length;

  @override
  void dispose() {
    for (final s in _subs.values) {
      s.cancel();
    }
    _seenSub?.cancel();
    super.dispose();
  }
}

class ActivityScreen extends StatelessWidget {
  final ActivityHub hub;
  const ActivityScreen({super.key, required this.hub});

  String _verb(Activity a) => switch (a.action) {
        'crea' => 'agregó',
        'edita' => 'editó',
        'borra' => 'eliminó',
        'restaura' => 'recuperó',
        'importa' => 'importó',
        'recurrente' => 'se creó automáticamente',
        _ => a.action,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Actividad'),
        actions: [
          TextButton(
              onPressed: Repo.markActivitySeen, child: const Text('Marcar leído')),
        ],
      ),
      body: ListenableBuilder(
        listenable: hub,
        builder: (context, _) {
          final list = hub.all;
          if (list.isEmpty) {
            return const Center(
                child: Padding(
              padding: EdgeInsets.all(32),
              child: Text('Aquí vas a ver lo que se agrega, edita o elimina en tus grupos.',
                  textAlign: TextAlign.center),
            ));
          }
          String? lastDay;
          final items = <Widget>[];
          for (final a in list.take(150)) {
            final day = shortDate(a.at);
            if (day != lastDay) {
              items.add(Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(day, style: theme.textTheme.titleSmall),
              ));
              lastDay = day;
            }
            final g = hub.groups[a.groupId];
            final who = a.action == 'recurrente'
                ? ''
                : (g?.nameOf(a.who) ?? '');
            final isNew = hub.isNew(a);
            items.add(ListTile(
              leading: CircleAvatar(
                backgroundColor: isNew
                    ? theme.colorScheme.primary
                    : theme.colorScheme.surfaceContainerHighest,
                foregroundColor: isNew
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSurfaceVariant,
                child: Icon(g == null ? Icons.group : groupIcon(g), size: 20),
              ),
              title: Text.rich(TextSpan(children: [
                if (who.isNotEmpty)
                  TextSpan(text: '$who ', style: const TextStyle(fontWeight: FontWeight.w600)),
                TextSpan(text: '${_verb(a)} '),
                TextSpan(text: '"${a.text}"', style: const TextStyle(fontWeight: FontWeight.w600)),
              ])),
              subtitle: Text('${g?.name ?? ''}'
                  '${a.amount > 0 ? ' · ${money(a.amount)}' : ''}'
                  ' · ${a.at.hour.toString().padLeft(2, '0')}:${a.at.minute.toString().padLeft(2, '0')}'),
              trailing: isNew
                  ? Icon(Icons.circle, size: 10, color: theme.colorScheme.primary)
                  : null,
            ));
          }
          items.add(const SizedBox(height: 32));
          return ListView(children: items);
        },
      ),
    );
  }
}
