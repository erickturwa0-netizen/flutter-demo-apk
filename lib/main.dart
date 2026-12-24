import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'protocol_registry.dart';

void main() => runApp(const EtuzaScannerApp());

class EtuzaScannerApp extends StatelessWidget {
  const EtuzaScannerApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ETUZA NETWORK SCANNER',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF00D6A3), brightness: Brightness.dark), useMaterial3: true, scaffoldBackgroundColor: const Color(0xFF08111F)),
    home: const ScannerHome(),
  );
}

enum ScanTransport { tcp, udp }
class PortResult {
  final int port;
  final String status;
  final int? latency;
  const PortResult(this.port, this.status, this.latency);
}

class ScannerHome extends StatefulWidget {
  const ScannerHome({super.key});
  @override
  State<ScannerHome> createState() => _ScannerHomeState();
}

class _ScannerHomeState extends State<ScannerHome> {
  final host = TextEditingController(text: '1.1.1.1');
  final firstPort = TextEditingController(text: '1');
  final lastPort = TextEditingController(text: '100');
  final search = TextEditingController();
  ScanTransport transport = ScanTransport.tcp;
  bool authorized = false, scanning = false, cancelled = false;
  double progress = 0;
  String status = 'Tayari kuanza ukaguzi';
  final List<PortResult> results = [];
  int catalogPage = 0;
  static const catalogPageSize = 20;
  int get catalogCount => protocolRegistry.length;

  @override
  void dispose() { host.dispose(); firstPort.dispose(); lastPort.dispose(); search.dispose(); super.dispose(); }

  Future<PortResult> tcpProbe(String target, int port) async {
    final watch = Stopwatch()..start();
    Socket? socket;
    try {
      socket = await Socket.connect(target, port, timeout: const Duration(milliseconds: 650));
      watch.stop();
      return PortResult(port, 'OPEN', watch.elapsedMilliseconds);
    } on SocketException catch (e) {
      watch.stop();
      final m = e.message.toLowerCase();
      if (m.contains('refused')) return PortResult(port, 'CLOSED', watch.elapsedMilliseconds);
      if (m.contains('timed out') || m.contains('timeout')) return PortResult(port, 'FILTERED', watch.elapsedMilliseconds);
      return PortResult(port, 'UNKNOWN', watch.elapsedMilliseconds);
    } on TimeoutException {
      watch.stop();
      return PortResult(port, 'FILTERED', watch.elapsedMilliseconds);
    } catch (_) {
      watch.stop();
      return PortResult(port, 'UNKNOWN', null);
    } finally { socket?.destroy(); }
  }

  Future<PortResult> udpProbe(String target, int port) async {
    RawDatagramSocket? socket;
    final watch = Stopwatch()..start();
    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      final address = (await InternetAddress.lookup(target)).first;
      socket.send([], address, port);
      await socket.firstWhere((event) => event == RawSocketEvent.read).timeout(const Duration(milliseconds: 700));
      final reply = socket.receive();
      watch.stop();
      return PortResult(port, reply == null ? 'UNKNOWN' : 'RESPONDED', watch.elapsedMilliseconds);
    } catch (_) {
      watch.stop();
      return PortResult(port, 'UNKNOWN', watch.elapsedMilliseconds);
    } finally { socket?.close(); }
  }

  Future<void> runScan() async {
    final target = host.text.trim();
    final a = int.tryParse(firstPort.text), b = int.tryParse(lastPort.text);
    if (!authorized) { notify('Thibitisha ruhusa ya kupima host hii.'); return; }
    if (target.isEmpty || a == null || b == null || a < 1 || b > 65535 || a > b) { notify('Weka host na port range sahihi (1–65535).'); return; }
    if (b - a > 255 && !await confirmLargeScan()) return;
    setState(() { scanning = true; cancelled = false; progress = 0; results.clear(); status = 'Inaanza ukaguzi wa ' + target; });
    final total = b - a + 1;
    var done = 0;
    const concurrency = 16;
    for (var base = a; base <= b && !cancelled; base += concurrency) {
      final stop = base + concurrency - 1 < b ? base + concurrency - 1 : b;
      final jobs = <Future<PortResult>>[];
      for (var p = base; p <= stop; p++) {
        jobs.add(transport == ScanTransport.tcp ? tcpProbe(target, p) : udpProbe(target, p));
      }
      final batch = await Future.wait(jobs);
      if (!mounted) return;
      setState(() { results.addAll(batch); done += batch.length; progress = done / total; status = 'Imepima ' + done.toString() + ' / ' + total.toString() + ' ports'; });
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
    if (!mounted) return;
    setState(() { scanning = false; status = cancelled ? 'Ukaguzi umesimamishwa' : 'Ukaguzi umekamilika'; });
  }

  Future<bool> confirmLargeScan() async => await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Full port scan'),
      content: const Text('Unapima zaidi ya ports 256. Hakikisha una ruhusa; scan inaweza kuchukua muda na kutumia data.'),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Ghairi')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Endelea'))],
    ),
  ) ?? false;

  void notify(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  List<ProtocolInfo> profiles() {
    final q = search.text.toLowerCase();
    final filtered = protocolRegistry.where((p) =>
      q.isEmpty || p.name.toLowerCase().contains(q) ||
      p.family.toLowerCase().contains(q) || p.transport.toLowerCase().contains(q) ||
      p.requirement.toLowerCase().contains(q)).toList();
    final start = catalogPage * catalogPageSize;
    return filtered.skip(start).take(catalogPageSize).toList();
  }

  int get filteredCatalogCount {
    final q = search.text.toLowerCase();
    return protocolRegistry.where((p) =>
      q.isEmpty || p.name.toLowerCase().contains(q) ||
      p.family.toLowerCase().contains(q) || p.transport.toLowerCase().contains(q) ||
      p.requirement.toLowerCase().contains(q)).length;
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(title: const Text('ETUZA NETWORK SCANNER', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)), bottom: const TabBar(tabs: [Tab(icon: Icon(Icons.radar), text: 'Scanner'), Tab(icon: Icon(Icons.hub_outlined), text: 'Profiles')])),
      body: TabBarView(children: [scannerTab(), profilesTab()]),
    ),
  );

  Widget scannerTab() => ListView(padding: const EdgeInsets.all(16), children: [
    section('NETWORK TARGET', Icons.wifi_tethering, [
      TextField(controller: host, decoration: const InputDecoration(labelText: 'Host / IP address', hintText: 'Mfano 192.168.1.1', prefixIcon: Icon(Icons.language))),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: TextField(controller: firstPort, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Port kutoka'))),
        const SizedBox(width: 12),
        Expanded(child: TextField(controller: lastPort, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Port hadi'))),
      ]),
      const SizedBox(height: 8),
      SegmentedButton<ScanTransport>(segments: const [ButtonSegment(value: ScanTransport.tcp, label: Text('TCP'), icon: Icon(Icons.cable)), ButtonSegment(value: ScanTransport.udp, label: Text('UDP'), icon: Icon(Icons.waves))], selected: {transport}, onSelectionChanged: scanning ? null : (v) => setState(() => transport = v.first)),
      CheckboxListTile(contentPadding: EdgeInsets.zero, value: authorized, onChanged: scanning ? null : (v) => setState(() => authorized = v ?? false), title: const Text('Nina ruhusa ya kupima host/network hii'), subtitle: const Text('Tumia tu kwenye mtandao wako au uliopewa ruhusa.'), controlAffinity: ListTileControlAffinity.leading),
      Row(children: [
        Expanded(child: FilledButton.icon(onPressed: scanning ? null : runScan, icon: const Icon(Icons.play_arrow), label: const Text('ANZA SCAN'))),
        if (scanning) ...[const SizedBox(width: 8), IconButton.filledTonal(onPressed: () => setState(() => cancelled = true), icon: const Icon(Icons.stop))],
      ]),
    ]),
    const SizedBox(height: 14),
    section('SCAN STATUS', Icons.monitor_heart, [
      Text(status), const SizedBox(height: 10),
      LinearProgressIndicator(value: scanning ? progress : (status == 'Ukaguzi umekamilika' ? 1 : 0)),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        stat('OPEN', results.where((r) => r.status == 'OPEN' || r.status == 'RESPONDED').length, Colors.greenAccent),
        stat('CLOSED', results.where((r) => r.status == 'CLOSED').length, Colors.redAccent),
        stat('FILTERED', results.where((r) => r.status == 'FILTERED').length, Colors.orangeAccent),
        stat('UNKNOWN', results.where((r) => r.status == 'UNKNOWN').length, Colors.blueGrey),
      ]),
    ]),
    const SizedBox(height: 14),
    section('MATOKEO', Icons.list_alt, [
      if (results.isEmpty) const Text('Matokeo yataonekana hapa baada ya scan.'),
      ...results.take(300).map((r) => ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text('Port ' + r.port.toString()), subtitle: Text(r.latency == null ? 'Muda haujapimika' : r.latency.toString() + ' ms'), trailing: Chip(label: Text(r.status), visualDensity: VisualDensity.compact))),
      if (results.length > 300) Text('Inaonyesha 300 kati ya ' + results.length.toString() + ' results.'),
      if (transport == ScanTransport.udp) const Text('UDP: kutopata jibu hakuthibitishi port imefungwa; inaonyeshwa UNKNOWN.', style: TextStyle(color: Colors.orangeAccent)),
    ]),
    const SizedBox(height: 12),
    const Text('Scan ya ports pekee haiwezi kuthibitisha kuwa tunnel itafanya kazi. Inahitaji endpoint, credentials halali na majaribio ya handshake/data.', style: TextStyle(color: Colors.white60, fontSize: 12)),
  ]);

  Widget profilesTab() => Column(children: [
    Padding(padding: const EdgeInsets.all(16), child: Column(children: [
      const Text('PROTOCOL & TUNNEL CATALOG', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
      const SizedBox(height: 6),
      Text('${protocolRegistry.length} protocol/tunnel entries · catalogue ya standards na implementations', style: const TextStyle(color: Colors.white60)),
      const SizedBox(height: 12),
      TextField(controller: search, onChanged: (_) => setState(() => catalogPage = 0), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Tafuta DNSTT, SSH, UDP, port...')),
    ])),
    Expanded(child: ListView(children: profiles().map((p) => Card(child: ListTile(
      leading: const Icon(Icons.hub_outlined, color: Color(0xFF00D6A3)),
      title: Text(p.name),
      subtitle: Text('${p.family} · ${p.transport}\\nInahitaji: ${p.requirement}\\nHaijathibitishwa kwenye network hii'),
      isThreeLine: true,
      trailing: const Chip(label: Text('UNVERIFIED')),
    ))).toList())),
    Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text('Katalogi si uthibitisho wa engine iliyojengwa ndani. WORKING itaonyeshwa tu baada ya protocol handshake na majaribio ya data.', style: TextStyle(color: Colors.orangeAccent, fontSize: 12))),
    Padding(padding: const EdgeInsets.all(12), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text('Ukurasa ' + (catalogPage + 1).toString() + ' / ' + ((filteredCatalogCount / catalogPageSize).ceil()).toString()),
      Row(children: [
        IconButton(onPressed: catalogPage > 0 ? () => setState(() => catalogPage--) : null, icon: const Icon(Icons.chevron_left)),
        IconButton(onPressed: (catalogPage + 1) * catalogPageSize < filteredCatalogCount ? () => setState(() => catalogPage++) : null, icon: const Icon(Icons.chevron_right)),
      ]),
    ])),
  ]);

  Widget section(String title, IconData icon, List<Widget> children) => Card(
    child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(icon, color: const Color(0xFF00D6A3)), const SizedBox(width: 8), Text(title, style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1))]),
      const Divider(height: 22), ...children,
    ])),
  );

  Widget stat(String label, int value, Color color) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8), decoration: BoxDecoration(color: color.withOpacity(.10), borderRadius: BorderRadius.circular(10), border: Border.all(color: color.withOpacity(.35))), child: Text(label + '  ' + value.toString(), style: TextStyle(color: color, fontWeight: FontWeight.bold)));
}
