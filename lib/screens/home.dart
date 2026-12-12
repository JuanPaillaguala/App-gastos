import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../bank.dart';
import '../data.dart';
import '../updates.dart';
import '../excel_io.dart';
import '../format.dart';
import '../group_style.dart';
import '../stats.dart';
import '../theme.dart';
import 'activity.dart';
import 'bank_screen.dart';
import 'charts.dart';
import 'group.dart';
import 'login.dart';


class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _tab = 0;
  late final Stream<List<Group>> _groups = Repo.myGroups();
  final _hub = ActivityHub();
  final _maintained = <String>{};
  int? _myBuild;
  int? _latestBuild;
  String _version = '';
  StreamSubscription<void>? _bankSub;

  @override
  void initState() {
    super.initState();
    Repo.saveProfile().ignore(); // una vez por sesión
    _maybeAskTheme();
    _checkVersion();
    _initBank();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bankSub?.cancel();
    _hub.dispose();
    super.dispose();
  }

  /// Avisos del banco: al tocar la notificación se abre la bandeja de pendientes.
  Future<void> _initBank() async {
    if (!Bank.supported) return;
    WidgetsBinding.instance.addObserver(this);
    Bank.init();
    _bankSub = Bank.openRequests.stream.listen((_) => _openPending());
    if (await Bank.takeOpenRequest()) _openPending();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) Bank.refresh();
  }

  bool _pendingOpen = false;
  Future<void> _openPending() async {
    if (_pendingOpen || !mounted) return;
    _pendingOpen = true;
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const BankPendingScreen()));
    _pendingOpen = false;
  }

  Future<void> _checkVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final mine = int.tryParse(info.buildNumber) ?? 0;
      if (kIsWeb) {
        // En la web siempre se carga la última versión: no hay aviso.
        if (mounted) setState(() => _version = 'web ${info.version} (${info.buildNumber})');
        return;
      }
      final fromDb = await Repo.checkLatestBuild(mine);
      final fromWeb = await fetchLatestApkBuild();
      final latest = [fromDb, fromWeb ?? 0].reduce((a, b) => a > b ? a : b);
      if (mounted) {
        setState(() {
          _myBuild = mine;
          _latestBuild = latest;
          _version = '${info.version} (${info.buildNumber})';
        });
      }
    } catch (_) {}
  }

  /// "Buscar actualización": revisa la última APK publicada y ofrece bajarla.
  Future<void> _checkNow() async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(const SnackBar(content: Text('Buscando actualización...')));
    final latest = await fetchLatestApkBuild();
    if (!mounted) return;
    messenger.hideCurrentSnackBar();
    final mine = _myBuild ?? 0;
    if (latest == null) {
      messenger.showSnackBar(const SnackBar(
          content: Text('No se pudo revisar. Revisa tu conexión e intenta de nuevo.')));
      return;
    }
    setState(() => _latestBuild = latest);
    if (latest <= mine) {
      messenger.showSnackBar(SnackBar(
          content: Text('Ya tienes la versión más reciente (versión $mine).')));
      return;
    }
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.system_update),
        title: const Text('Hay una versión nueva'),
        content: Text('Tienes la versión $mine y está disponible la $latest.\n\n'
            'Se descargará el archivo; ábrelo y toca "Instalar" o "Actualizar". '
            'Tus datos no se pierden.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Después')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Descargar')),
        ],
      ),
    );
    if (go == true) openReleases();
  }

  /// La primera vez, cada persona elige su color.
  Future<void> _maybeAskTheme() async {
    try {
      final d = await FirebaseFirestore.instance.collection('users').doc(me.uid).get();
      if (d.data()?['theme'] == null && mounted) {
        await Navigator.push(context,
            MaterialPageRoute(builder: (_) => const AppearanceScreen(firstTime: true)));
      }
    } catch (_) {}
  }

  /// Una vez por sesión y grupo: calcula totales si faltan y crea recurrentes.
  void _maintain(List<Group> groups) {
    for (final g in groups) {
      if (!_maintained.add(g.id)) continue;
      () async {
        try {
          if (g.statsVersion < statsVersion) await Repo.rebuildStats(g.id);
          await Repo.runRecurring(g.id);
        } catch (_) {}
      }();
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Group>>(
      stream: _groups,
      builder: (context, snap) {
        final groups = snap.data;
        if (groups != null) {
          _hub.setGroups(groups);
          _maintain(groups);
        }
        final update = _latestBuild != null && _myBuild != null && _latestBuild! > _myBuild!;
        final pages = [
          _GroupsTab(groups: groups, error: snap.error, update: update),
          ActivityScreen(hub: _hub),
          groups == null
              ? const Center(child: CircularProgressIndicator())
              : ChartsScreen(groups: groups),
          _AccountTab(groups: groups, version: _version, update: update, onCheck: _checkNow),
        ];
        return Scaffold(
          body: IndexedStack(index: _tab, children: pages),
          bottomNavigationBar: ListenableBuilder(
            listenable: Listenable.merge([_hub, Bank.pending]),
            builder: (context, _) {
              final unread = _hub.unread;
              final bank = Bank.pending.value.length;
              return NavigationBar(
                selectedIndex: _tab,
                onDestinationSelected: (i) {
                  setState(() => _tab = i);
                  if (i == 1 && unread > 0) {
                    // Al mirar la actividad, queda como leída.
                    Future.delayed(const Duration(seconds: 2), Repo.markActivitySeen);
                  }
                },
                destinations: [
                  NavigationDestination(
                      icon: Badge(
                          isLabelVisible: bank > 0,
                          label: Text('$bank'),
                          child: const Icon(Icons.groups_outlined)),
                      selectedIcon: const Icon(Icons.groups),
                      label: 'Grupos'),
                  NavigationDestination(
                    icon: Badge(
                      isLabelVisible: unread > 0,
                      label: Text('$unread'),
                      child: const Icon(Icons.notifications_none),
                    ),
                    selectedIcon: const Icon(Icons.notifications),
                    label: 'Actividad',
                  ),
                  const NavigationDestination(
                      icon: Icon(Icons.pie_chart_outline), selectedIcon: Icon(Icons.pie_chart), label: 'Gráficos'),
                  NavigationDestination(
                    icon: Badge(isLabelVisible: update, child: const Icon(Icons.person_outline)),
                    selectedIcon: const Icon(Icons.person),
                    label: 'Cuenta',
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

/// Abre la descarga de la última APK (Android la ofrece instalar encima).
Future<void> openReleases() =>
    launchUrl(Uri.parse(apkUrl), mode: LaunchMode.externalApplication);

Future<void> openWebApp() =>
    launchUrl(Uri.parse(webAppUrl), mode: LaunchMode.externalApplication);

class _AccountTab extends StatelessWidget {
  final List<Group>? groups;
  final String version;
  final bool update;
  final VoidCallback onCheck;
  const _AccountTab(
      {required this.groups, required this.version, required this.update, required this.onCheck});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Cuenta')),
      body: ListView(children: [
        ListTile(
          leading: CircleAvatar(
            radius: 24,
            backgroundImage: me.photoURL == null ? null : NetworkImage(me.photoURL!),
            child: me.photoURL == null ? const Icon(Icons.person) : null,
          ),
          title: Text(me.displayName ?? '', style: theme.textTheme.titleMedium),
          subtitle: Text(me.email ?? ''),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.palette_outlined),
          title: const Text('Apariencia'),
          subtitle: const Text('Color de la app y modo claro u oscuro'),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const AppearanceScreen())),
        ),
        if (Bank.supported)
          ListTile(
            leading: const Icon(Icons.credit_card),
            title: const Text('Leer avisos del banco'),
            subtitle: const Text('Compras con CMR quedan como gastos pendientes'),
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const BankSettingsScreen())),
          ),
        ListTile(
          leading: const Icon(Icons.save_alt),
          title: const Text('Descargar todo en Excel'),
          subtitle: const Text('Respaldo de todos tus grupos'),
          onTap: groups == null
              ? null
              : () async {
                  try {
                    await shareExport(groups!);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('No se pudo exportar: $e')));
                    }
                  }
                },
        ),
        if (kIsWeb)
          ListTile(
            leading: const Icon(Icons.android),
            title: const Text('Descargar app para Android'),
            subtitle: Text('Versión web $version'),
            onTap: openReleases,
          )
        else ...[
          ListTile(
            leading: Badge(isLabelVisible: update, child: const Icon(Icons.system_update)),
            title: Text(update ? 'Hay una versión nueva' : 'Buscar actualización'),
            subtitle: Text(update ? 'Toca para descargarla' : 'Tienes la versión $version'),
            onTap: update ? openReleases : onCheck,
          ),
          ListTile(
            leading: const Icon(Icons.computer),
            title: const Text('Usar en el PC'),
            subtitle: const Text('app-gastos-4b280.web.app'),
            onTap: openWebApp,
            trailing: IconButton(
              tooltip: 'Copiar enlace',
              icon: const Icon(Icons.copy),
              onPressed: () {
                Clipboard.setData(const ClipboardData(text: webAppUrl));
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Enlace copiado')));
              },
            ),
          ),
        ],
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Cerrar sesión'),
          onTap: signOut,
        ),
      ]),
    );
  }
}

class _GroupsTab extends StatelessWidget {
  final List<Group>? groups;
  final Object? error;
  final bool update;
  const _GroupsTab({required this.groups, this.error, required this.update});

  @override
  Widget build(BuildContext context) {
    final groups = this.groups;
    return Scaffold(
      appBar: AppBar(
        title: Text('Hola, ${(me.displayName ?? '').split(' ').first}',
            style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _createGroup(context),
        icon: const Icon(Icons.group_add),
        label: const Text('Nuevo grupo'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          if (update)
            Card(
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              color: Theme.of(context).colorScheme.tertiaryContainer,
              child: ListTile(
                leading: const Icon(Icons.system_update),
                title: const Text('Hay una versión nueva de la app'),
                subtitle: const Text('Toca para descargarla e instalarla encima'),
                onTap: openReleases,
              ),
            ),
          const _BankBanner(),
          const _Invites(),
          if (error != null)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Error al cargar: $error'),
            )
          else if (groups == null)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            _HomeSummary(groups),
            ..._sections(context, groups),
          ],
        ],
      ),
    );
  }

  List<Widget> _sections(BuildContext context, List<Group> groups) {
    final theme = Theme.of(context);
    final personal = groups.where((g) => g.personal).toList();
    final shared = groups.where((g) => !g.personal).toList();
    Widget header(String t, String sub) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: theme.textTheme.titleSmall),
            Text(sub, style: theme.textTheme.bodySmall),
          ]),
        );
    return [
      header('Compartidos', 'Visibles para los miembros de cada grupo'),
      if (shared.isEmpty)
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Aún no tienes grupos compartidos. Crea uno (por ejemplo '
              '"Casa") e invita a tu pareja con su correo de Google.'),
        ),
      for (final g in shared) _GroupTile(g),
      header('Personal', 'Solo tú lo ves'),
      if (personal.isEmpty)
        ListTile(
          leading: const CircleAvatar(child: Icon(Icons.lock_outline)),
          title: const Text('Crear "Mis finanzas"'),
          subtitle: const Text('Lleva tus ingresos y gastos personales'),
          onTap: () {
            final id = Repo.createPersonal();
            Navigator.push(context,
                MaterialPageRoute(builder: (_) => GroupScreen(groupId: id)));
          },
        ),
      for (final g in personal) _GroupTile(g),
    ];
  }

  Future<void> _createGroup(BuildContext context) async {
    final name = TextEditingController();
    final email = TextEditingController();
    var personal = false;
    String? icon;
    int? color;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Nuevo grupo'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Compartido'), icon: Icon(Icons.group)),
                ButtonSegment(value: true, label: Text('Personal'), icon: Icon(Icons.lock_outline)),
              ],
              selected: {personal},
              onSelectionChanged: (v) => setState(() => personal = v.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                  labelText: personal ? 'Nombre (ej: Mis finanzas)' : 'Nombre (ej: Casa)'),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: Icon(groupIcons[icon] ?? (personal ? Icons.lock_outline : Icons.favorite),
                    color: color == null ? null : Color(color!)),
                label: const Text('Ícono y color'),
                onPressed: () async {
                  final r = await pickGroupStyle(ctx, icon: icon, color: color);
                  if (r != null) setState(() => (icon, color) = r);
                },
              ),
            ),
            if (!personal) ...[
              const SizedBox(height: 12),
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                    labelText: 'Correo a invitar (opcional)',
                    helperText: 'El correo de Google de la otra persona'),
              ),
            ] else ...[
              const SizedBox(height: 12),
              const Text('Solo tú vas a ver este grupo. Puedes anotar ingresos y gastos.'),
            ],
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Crear')),
          ],
        ),
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      final e = email.text.trim();
      final id = personal
          ? Repo.createPersonal(name: name.text.trim(), icon: icon, color: color)
          : Repo.createGroup(name.text.trim(), [if (e.contains('@')) e],
              icon: icon, color: color);
      if (context.mounted) {
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => GroupScreen(groupId: id)));
      }
    }
  }
}

/// Aviso arriba en el inicio cuando hay compras del banco por confirmar.
class _BankBanner extends StatelessWidget {
  const _BankBanner();

  @override
  Widget build(BuildContext context) {
    if (!Bank.supported) return const SizedBox.shrink();
    return ValueListenableBuilder<List<BankItem>>(
      valueListenable: Bank.pending,
      builder: (context, items, _) {
        if (items.isEmpty) return const SizedBox.shrink();
        final total = items.fold<int>(0, (s, i) => s + i.amount);
        final n = items.length;
        return Card(
          margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          color: Theme.of(context).colorScheme.secondaryContainer,
          child: ListTile(
            leading: Badge(label: Text('$n'), child: const Icon(Icons.credit_card)),
            title: Text(n == 1
                ? '1 gasto pendiente del banco'
                : '$n gastos pendientes del banco'),
            subtitle: Text('${money(total)} por confirmar · toca para revisarlos'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const BankPendingScreen())),
          ),
        );
      },
    );
  }
}

/// Resumen arriba en el inicio: saldo total y gasto del mes.
class _HomeSummary extends StatelessWidget {
  final List<Group> groups;
  const _HomeSummary(this.groups);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final net = groups
        .where((g) => !g.personal)
        .fold(0, (a, g) => a + (g.balances[me.uid] ?? 0));
    final mk = monthKey(DateTime.now());
    final month = groups.fold(0, (a, g) => a + g.stats.total(mk, uid: me.uid));
    final prevMk = monthKey(DateTime(DateTime.now().year, DateTime.now().month - 1));
    final prev = groups.fold(0, (a, g) => a + g.stats.total(prevMk, uid: me.uid));
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(net == 0 ? 'Estás al día' : (net > 0 ? 'En total te deben' : 'En total debes'),
                  style: theme.textTheme.labelLarge?.copyWith(color: scheme.onPrimaryContainer)),
              if (net != 0)
                Text(money(net.abs()),
                    style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold, color: scheme.onPrimaryContainer)),
            ]),
          ),
          Container(width: 1, height: 44, color: scheme.onPrimaryContainer.withValues(alpha: 0.2)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Tus gastos de ${monthTitle(DateTime.now()).split(' ').first.toLowerCase()}',
                  style: theme.textTheme.labelLarge?.copyWith(color: scheme.onPrimaryContainer)),
              Text(money(month),
                  style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold, color: scheme.onPrimaryContainer)),
              if (prev > 0)
                Text('Mes pasado: ${money(prev)}',
                    style: theme.textTheme.bodySmall?.copyWith(color: scheme.onPrimaryContainer)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Invites extends StatelessWidget {
  const _Invites();
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Group>>(
      stream: Repo.myInvites(),
      builder: (context, snap) {
        final inv = snap.data ?? const [];
        return Column(children: [
          for (final g in inv)
            Card(
              margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: ListTile(
                leading: const Icon(Icons.mail),
                title: Text('Invitación a "${g.name}"'),
                subtitle: Text('De ${g.info[g.createdBy]?.name ?? 'alguien'}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                      tooltip: 'Rechazar',
                      onPressed: () => Repo.declineInvite(g),
                      icon: const Icon(Icons.close)),
                  FilledButton(
                      onPressed: () => Repo.acceptInvite(g),
                      child: const Text('Unirme')),
                ]),
              ),
            ),
        ]);
      },
    );
  }
}

class _GroupTile extends StatelessWidget {
  final Group g;
  const _GroupTile(this.g);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = groupScheme(context, g);
    Widget trailing;
    String subtitle;
    if (g.personal) {
      final spent = g.stats.total(monthKey(DateTime.now()));
      subtitle = 'Personal · solo tú';
      trailing = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('gastos del mes', style: theme.textTheme.labelSmall),
          Text(money(spent), style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      );
    } else {
      subtitle = g.members.map((u) => g.nameOf(u)).join(', ');
      final mine = g.balances[me.uid] ?? 0;
      trailing = mine == 0
          ? const Text('al día')
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(mine > 0 ? 'te deben' : 'debes', style: theme.textTheme.labelSmall),
                Text(money(mine.abs()),
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: mine > 0 ? positiveColor(context) : negativeColor(context))),
              ],
            );
    }
    return ListTile(
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.center,
        child: Icon(groupIcon(g), color: scheme.onPrimaryContainer),
      ),
      title: Text(g.name),
      subtitle: Text(subtitle),
      trailing: trailing,
      onTap: () => Navigator.push(
          context, MaterialPageRoute(builder: (_) => GroupScreen(groupId: g.id))),
    );
  }
}
