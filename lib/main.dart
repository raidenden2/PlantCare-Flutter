import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await initializeDateFormatting('id_ID', null);

  runApp(const PlantCareApp());
}

class Plant {
  Plant(
      {required this.id,
      required this.name,
      required this.type,
      required this.location,
      required this.interval,
      required this.lastWatered,
      List<DateTime>? history})
      : history = history ?? [];
  final String id;
  String name, type, location;
  int interval;
  DateTime lastWatered;
  final List<DateTime> history;

  int get effectiveInterval {
    final m = lastWatered.month;
    return (m >= 11 || m <= 3) ? (interval * 1.5).ceil() : interval;
  }

  DateTime get nextWatering => DateTime(
      lastWatered.year, lastWatered.month, lastWatered.day + effectiveInterval);
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type,
        'location': location,
        'interval': interval,
        'lastWatered': lastWatered.toIso8601String(),
        'history': history.map((d) => d.toIso8601String()).toList()
      };
  factory Plant.fromJson(Map<String, dynamic> j) => Plant(
      id: j['id'],
      name: j['name'],
      type: j['type'],
      location: j['location'],
      interval: j['interval'],
      lastWatered: DateTime.parse(j['lastWatered']),
      history:
          (j['history'] as List? ?? []).map((e) => DateTime.parse(e)).toList());
}

class PlantCareApp extends StatelessWidget {
  const PlantCareApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
      title: 'Perawatan Tanaman',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF287A55)),
          scaffoldBackgroundColor: const Color(0xFFF5F8F4)),
      home: const HomePage());
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final plants = <Plant>[];
  bool loading = true;
  int tab = 0;
  DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('plants');
    if (raw != null) {
      try {
        plants.addAll((jsonDecode(raw) as List).map((e) => Plant.fromJson(e)));
      } catch (_) {}
    }
    if (plants.isEmpty) {
      final d = dateOnly(DateTime.now());
      plants.addAll([
        Plant(
            id: 'sample1',
            name: 'Monstera',
            type: 'Tanaman hias',
            location: 'Ruang tamu',
            interval: 3,
            lastWatered: d.subtract(const Duration(days: 3)),
            history: [d.subtract(const Duration(days: 3))]),
        Plant(
            id: 'sample2',
            name: 'Lidah Mertua',
            type: 'Sukulen',
            location: 'Teras',
            interval: 7,
            lastWatered: d.subtract(const Duration(days: 2)),
            history: [d.subtract(const Duration(days: 2))]),
      ]);
      await save();
    }
    if (!mounted) return;
    setState(() => loading = false);
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'plants', jsonEncode(plants.map((p) => p.toJson()).toList()));
  }

  List<Plant> get due => plants
      .where((p) => !p.nextWatering.isAfter(dateOnly(DateTime.now())))
      .toList()
    ..sort((a, b) => a.nextWatering.compareTo(b.nextWatering));
  List<Plant> get today => plants
      .where((p) => dateOnly(p.nextWatering) == dateOnly(DateTime.now()))
      .toList();

  Future<void> watered(Plant p) async {
    final d = dateOnly(DateTime.now());
    p.lastWatered = d;
    p.history.add(d);
    await save();
    setState(() {});
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${p.name} sudah dicatat disiram.'),
        ),
      );
    }
  }

  Future<void> form({Plant? p}) async {
    final name = TextEditingController(text: p?.name ?? '');
    final type = TextEditingController(text: p?.type ?? '');
    final location = TextEditingController(text: p?.location ?? '');
    final interval = TextEditingController(text: '${p?.interval ?? 3}');
    DateTime last = p?.lastWatered ?? dateOnly(DateTime.now());
    final key = GlobalKey<FormState>();
    await showDialog<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
            builder: (context, refresh) => AlertDialog(
                    title: Text(p == null ? 'Tambah tanaman' : 'Edit tanaman'),
                    content: SizedBox(
                        width: 420,
                        child: Form(
                            key: key,
                            child: SingleChildScrollView(
                                child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                  field(name, 'Nama tanaman'),
                                  field(type, 'Jenis tanaman'),
                                  field(location, 'Lokasi tanaman'),
                                  field(interval, 'Interval siram (hari)',
                                      number: true),
                                  Row(children: [
                                    const Expanded(
                                        child: Text('Terakhir disiram')),
                                    TextButton(
                                        onPressed: () async {
                                          final d = await showDatePicker(
                                              context: context,
                                              initialDate: last,
                                              firstDate: DateTime(2000),
                                              lastDate: DateTime(2100));
                                          if (d != null) {
                                            refresh(() => last = d);
                                          }
                                        },
                                        child: Text(DateFormat('d MMM yyyy')
                                            .format(last)))
                                  ])
                                ])))),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Batal')),
                      FilledButton(
                          onPressed: () async {
                            if (!key.currentState!.validate()) return;
                            if (p == null) {
                              plants.add(Plant(
                                  id: DateTime.now()
                                      .microsecondsSinceEpoch
                                      .toString(),
                                  name: name.text.trim(),
                                  type: type.text.trim(),
                                  location: location.text.trim(),
                                  interval: int.parse(interval.text),
                                  lastWatered: dateOnly(last),
                                  history: [dateOnly(last)]));
                            } else {
                              p.name = name.text.trim();
                              p.type = type.text.trim();
                              p.location = location.text.trim();
                              p.interval = int.parse(interval.text);
                              p.lastWatered = dateOnly(last);
                            }
                            await save();
                            if (mounted) setState(() {});
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext);
                            }
                          },
                          child: const Text('Simpan'))
                    ])));
  }

  Widget field(TextEditingController c, String label, {bool number = false}) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextFormField(
              controller: c,
              keyboardType: number ? TextInputType.number : TextInputType.text,
              decoration: InputDecoration(
                  labelText: label, border: const OutlineInputBorder()),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Wajib diisi';
                if (number && (int.tryParse(v) == null || int.parse(v) < 1)) {
                  return 'Minimal 1 hari';
                }
                return null;
              }));

  Future<void> remove(Plant p) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
                title: const Text('Hapus tanaman?'),
                content: Text('Hapus ${p.name} beserta riwayatnya?'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: const Text('Batal')),
                  FilledButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('Hapus'))
                ]));
    if (ok == true) {
      plants.removeWhere((x) => x.id == p.id);
      await save();
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final pages = [dashboard(), plantPage(), historyPage()];
    return Scaffold(
        appBar: AppBar(
            title: const Row(children: [
              Icon(Icons.eco, color: Color(0xFF287A55)),
              SizedBox(width: 8),
              Text('Perawatan Tanaman',
                  style: TextStyle(fontWeight: FontWeight.bold))
            ]),
            actions: [
              Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: OutlinedButton.icon(
                      onPressed: () => form(),
                      icon: const Icon(Icons.add),
                      label: const Text('Tambah tanaman')))
            ]),
        body: Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1050),
                child: Padding(
                    padding: const EdgeInsets.all(20), child: pages[tab]))),
        bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined), label: 'Dashboard'),
              NavigationDestination(
                  icon: Icon(Icons.local_florist_outlined), label: 'Tanaman'),
              NavigationDestination(icon: Icon(Icons.history), label: 'Riwayat')
            ]),
        floatingActionButton: FloatingActionButton.extended(
            onPressed: () => form(),
            icon: const Icon(Icons.add),
            label: const Text('Tambah')));
  }

  Widget dashboard() {
    final late = due
        .where(
            (p) => dateOnly(p.nextWatering).isBefore(dateOnly(DateTime.now())))
        .length;
    return ListView(children: [
      Text('Halo, Plant Parent! 🌱',
          style: Theme.of(context)
              .textTheme
              .headlineMedium
              ?.copyWith(fontWeight: FontWeight.bold)),
      Text(DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(DateTime.now()),
          style: const TextStyle(color: Colors.black54)),
      const SizedBox(height: 18),
      Wrap(spacing: 12, runSpacing: 12, children: [
        stat('Total tanaman', '${plants.length}', Icons.spa),
        stat('Jadwal hari ini', '${today.length}', Icons.water_drop),
        stat('Terlambat', '$late', Icons.warning_amber)
      ]),
      const SizedBox(height: 24),
      heading(
          'Perlu disiram', 'Tanaman yang jadwalnya hari ini atau sudah lewat'),
      const SizedBox(height: 10),
      if (due.isEmpty)
        empty('Semua tanaman aman!', 'Belum ada tanaman yang perlu disiram.')
      else
        ...due.map((p) => tile(p, actions: true)),
      const SizedBox(height: 22),
      heading('Koleksi tanaman', 'Ringkasan tanamanmu'),
      const SizedBox(height: 10),
      if (plants.isEmpty)
        empty('Belum ada tanaman', 'Tambahkan tanaman pertamamu.')
      else
        ...plants.take(4).map((p) => tile(p))
    ]);
  }

  Widget plantPage() => ListView(children: [
        heading('Koleksi tanaman', 'Kelola data dan jadwal penyiraman'),
        const SizedBox(height: 12),
        if (plants.isEmpty)
          empty('Belum ada tanaman', 'Tekan Tambah tanaman untuk memulai.')
        else
          ...plants.map((p) => tile(p, actions: true))
      ]);

  Widget historyPage() => ListView(children: [
        heading('Riwayat penyiraman', 'Catatan penyiraman setiap tanaman'),
        const SizedBox(height: 12),
        if (plants.every((p) => p.history.isEmpty))
          empty('Belum ada riwayat', 'Riwayat muncul setelah tanaman disiram.')
        else
          ...plants
              .expand((p) => p.history.map((d) => Card(
                  child: ListTile(
                      leading:
                          const CircleAvatar(child: Icon(Icons.water_drop)),
                      title: Text(p.name),
                      subtitle: Text(p.location),
                      trailing: Text(DateFormat('d MMM yyyy').format(d))))))
              .toList()
              .reversed
      ]);

  Widget stat(String title, String value, IconData icon) => SizedBox(
      width: 210,
      child: Card(
          child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(children: [
                CircleAvatar(child: Icon(icon, color: const Color(0xFF287A55))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        softWrap: true,
                        style: const TextStyle(color: Colors.black54),
                      ),
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ]))));

  Widget heading(String a, String b) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(a,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
        Text(b, style: const TextStyle(color: Colors.black54))
      ]);

  Widget tile(Plant p, {bool actions = false}) {
    final now = dateOnly(DateTime.now()), dueDate = dateOnly(p.nextWatering);
    final late = dueDate.isBefore(now), isToday = dueDate == now;
    final status = late
        ? 'Terlambat ${now.difference(dueDate).inDays} hari'
        : isToday
            ? 'Perlu disiram hari ini'
            : 'Jadwal ${DateFormat('d MMM yyyy').format(dueDate)}';
    return Card(
        margin: const EdgeInsets.only(bottom: 9),
        child: ListTile(
            leading: const CircleAvatar(
                backgroundColor: Color(0xFFE4F1E7),
                child: Icon(Icons.local_florist, color: Color(0xFF287A55))),
            title: Text(p.name,
                style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
                '${p.type} • ${p.location}\\n$status • Interval ${p.interval} hari'),
            isThreeLine: true,
            trailing: Wrap(spacing: 0, children: [
              if (actions)
                IconButton(
                    tooltip: 'Sudah disiram',
                    onPressed: () => watered(p),
                    icon:
                        const Icon(Icons.water_drop, color: Color(0xFF287A55))),
              IconButton(
                  tooltip: 'Edit',
                  onPressed: () => form(p: p),
                  icon: const Icon(Icons.edit_outlined)),
              IconButton(
                  tooltip: 'Hapus',
                  onPressed: () => remove(p),
                  icon: const Icon(Icons.delete_outline))
            ])));
  }

  Widget empty(String a, String b) => Card(
      child: Padding(
          padding: const EdgeInsets.all(25),
          child: Center(
              child: Column(children: [
            const Icon(Icons.spa_outlined, size: 40, color: Color(0xFF287A55)),
            const SizedBox(height: 8),
            Text(a,
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
            Text(b)
          ]))));
}
