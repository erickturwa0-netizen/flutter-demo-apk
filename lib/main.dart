import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dartssh2/dartssh2.dart';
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

class SshTestResult {
  final String name;
  final String status;
  final String detail;
  const SshTestResult(this.name, this.status, this.detail);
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
  final sshHost = TextEditingController();
  final sshUsername = TextEditingController();
  final sshPassword = TextEditingController();
  final sshPort = TextEditingController(text: '22');
  bool sshScanning = false;
  String sshStatus = 'Weka SSH server na credentials zako';
  final List<SshTestResult> sshResults = [];
  ScanTransport transport = ScanTransport.tcp;
  bool authorized = false, scanning = false, cancelled = false;
  double progress = 0;
  String status = 'Tayari kuanza ukaguzi';
  final List<PortResult> results = [];
  int catalogPage = 0;
  static const catalogPageSize = 20;
  int get catalogCount => protocolRegistry.length;

  @override
  void dispose() { host.dispose(); firstPort.dispose(); lastPort.dispose(); search.dispose(); sshHost.dispose(); sshUsername.dispose(); sshPassword.dispose(); sshPort.dispose(); super.dispose(); }


  Future<bool> verifySshHostKey(String type, List<int> fingerprint) async {
    if (!mounted) return false;
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Thibitisha SSH server'),
        content: SelectableText('Aina ya key: $type\\nFingerprint: ${utf8.decode(fingerprint)}\\n\\nKubali tu ikiwa una uhakika huu ni server yako.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('KATAA')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('AMINI SERVER HII')),
        ],
      ),
    );
    return accepted == true;
  }

  Future<List<int>> readSocksBytes(StreamIterator<List<int>> iterator, List<int> buffer, int count) async {
    while (buffer.length < count) {
      if (!await iterator.moveNext()) throw const SocketException('SOCKS5 connection closed');
      buffer.addAll(iterator.current);
    }
    final bytes = buffer.sublist(0, count);
    buffer.removeRange(0, count);
    return bytes;
  }


  Future<String> readSocksLine(StreamIterator<List<int>> iterator, List<int> buffer) async {
    final line = <int>[];
    while (true) {
      final next = await readSocksBytes(iterator, buffer, 1);
      line.add(next[0]);
      if (line.length >= 2 && line[line.length - 2] == 13 && line.last == 10) {
        return utf8.decode(line).trim();
      }
      if (line.length > 512) throw const SocketException('HTTP status line too long');
    }
  }

  Future<String> testSocks5Internet(String proxyHost, int proxyPort) async {
    Socket? socket;
    StreamIterator<List<int>>? iterator;
    final buffer = <int>[];
    try {
      socket = await Socket.connect(proxyHost, proxyPort, timeout: const Duration(seconds: 8));
      iterator = StreamIterator<List<int>>(socket.cast<List<int>>());
      socket.add([5, 1, 0]);
      await socket.flush();
      final greeting = await readSocksBytes(iterator, buffer, 2).timeout(const Duration(seconds: 8));
      if (greeting[0] != 5 || greeting[1] != 0) throw const SocketException('SOCKS5 no-auth handshake rejected');

      final domain = utf8.encode('example.com');
      socket.add([5, 1, 0, 3, domain.length, ...domain, 0, 80]);
      await socket.flush();
      final reply = await readSocksBytes(iterator, buffer, 4).timeout(const Duration(seconds: 10));
      if (reply[0] != 5 || reply[1] != 0) throw SocketException('SOCKS5 CONNECT failed: code ${reply[1]}');
      var addressLength = 0;
      if (reply[3] == 1) {
        addressLength = 4;
      } else if (reply[3] == 4) {
        addressLength = 16;
      } else if (reply[3] == 3) {
        addressLength = (await readSocksBytes(iterator, buffer, 1))[0];
      } else {
        throw const SocketException('SOCKS5 returned unknown address type');
      }
      await readSocksBytes(iterator, buffer, addressLength + 2);
      socket.write('GET / HTTP/1.1\\r\\nHost: example.com\\r\\nConnection: close\\r\\n\\r\\n');
      await socket.flush();
      final firstLine = await readSocksLine(iterator, buffer).timeout(const Duration(seconds: 12));
      if (!firstLine.startsWith('HTTP/')) throw SocketException('Unexpected HTTP response: $firstLine');
      return firstLine;
    } finally {
      await iterator?.cancel();
      socket?.destroy();
    }
  }

  Future<void> runSshScan() async {
    final target = sshHost.text.trim();
    final user = sshUsername.text.trim();
    final password = sshPassword.text;
    final port = int.tryParse(sshPort.text.trim());
    if (target.isEmpty || user.isEmpty || password.isEmpty || port == null || port < 1 || port > 65535) {
      notify('Jaza SSH server, username, password na port sahihi.');
      return;
    }
    setState(() {
      sshScanning = true;
      sshResults.clear();
      sshStatus = 'Inaunganisha SSH...';
    });
    SSHClient? client;
    try {
      final socket = await SSHSocket.connect(target, port).timeout(const Duration(seconds: 10));
      client = SSHClient(
        socket,
        username: user,
        onPasswordRequest: () => password,
        preferredAuthMethods: const [SSHAuthMethod.password],
        handshakeTimeout: const Duration(seconds: 15),
        authTimeout: const Duration(seconds: 20),
        onVerifyHostKey: verifySshHostKey,
      );
      await client.authenticated.timeout(const Duration(seconds: 25));
      if (!mounted) return;
      setState(() {
        sshResults.add(SshTestResult('SSH login + authentication', 'WORKING', 'SSH server imethibitishwa na credentials zimekubaliwa. ${client!.remoteVersion}'));
        sshStatus = 'SSH imeingia. Inapima SSH + SOCKS5 internet...';
      });

      final proxy = await client.forwardDynamic(
        bindHost: '127.0.0.1',
        bindPort: 0,
        options: const SSHDynamicForwardOptions(
          handshakeTimeout: Duration(seconds: 8),
          connectTimeout: Duration(seconds: 12),
          maxConnections: 8,
        ),
      );
      final response = await testSocks5Internet(proxy.host, proxy.port);
      if (!mounted) return;
      setState(() {
        sshResults.add(SshTestResult('SSH + SOCKS5 (dynamic forwarding)', 'WORKING', 'SOCKS5 imepitisha HTTPS hadi example.com. Jibu: $response'));
        sshStatus = 'Majaribio ya SSH na SOCKS5 yamekamilika.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        sshResults.add(SshTestResult('SSH / forwarding test', 'FAILED', e.toString()));
        sshStatus = 'Jaribio halijakamilika: ${e.toString()}';
      });
    } finally {
      client?.close();
      if (mounted) setState(() => sshScanning = false);
      sshPassword.clear();
    }
  }

  Widget sshScannerTab() => ListView(padding: const EdgeInsets.all(16), children: [
    section('SSH SERVER DETAILS', Icons.security, [
      TextField(controller: sshHost, enabled: !sshScanning, decoration: const InputDecoration(labelText: 'SSH Server (IP / Domain)', hintText: 'Mfano: ssh.example.com', prefixIcon: Icon(Icons.dns))),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: TextField(controller: sshUsername, enabled: !sshScanning, decoration: const InputDecoration(labelText: 'SSH Username', prefixIcon: Icon(Icons.person)))),
        const SizedBox(width: 10),
        SizedBox(width: 104, child: TextField(controller: sshPort, enabled: !sshScanning, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Port'))),
      ]),
      const SizedBox(height: 10),
      TextField(controller: sshPassword, enabled: !sshScanning, obscureText: true, decoration: const InputDecoration(labelText: 'SSH Password', prefixIcon: Icon(Icons.password))),
      const SizedBox(height: 12),
      SizedBox(width: double.infinity, child: FilledButton.icon(
        onPressed: sshScanning ? null : runSshScan,
        icon: sshScanning ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.radar),
        label: Text(sshScanning ? 'INASCAN...' : 'SCAN SSH TUNNELS'),
      )),
      const SizedBox(height: 8),
      const Text('Credentials zinatumika kwenye simu kwa jaribio hili tu; hazihifadhiwi kwenye app. Utaombwa kuthibitisha fingerprint ya SSH server kabla ya kuingia.', style: TextStyle(color: Colors.white60, fontSize: 12)),
    ]),
    const SizedBox(height: 14),
    section('SCAN STATUS', Icons.monitor_heart, [
      Text(sshStatus),
      const SizedBox(height: 10),
      if (sshScanning) const LinearProgressIndicator(),
      if (sshResults.isEmpty) const Text('Matokeo ya SSH yataonekana hapa.'),
      ...sshResults.map((r) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(r.status == 'WORKING' ? Icons.check_circle : Icons.error, color: r.status == 'WORKING' ? Colors.greenAccent : Colors.redAccent),
        title: Text(r.name),
        subtitle: Text(r.detail),
        trailing: Chip(label: Text(r.status)),
      )),
    ]),
    const SizedBox(height: 14),
    section('TUNNELS ZINAZOHITAJI CONFIG YAKE', Icons.hub_outlined, [
      const ListTile(dense: true, title: Text('DNSTT + SSH'), subtitle: Text('Inahitaji DNSTT server, public key na DNS resolver.'), trailing: Chip(label: Text('NEEDS CONFIG'))),
      const ListTile(dense: true, title: Text('Slipstream + SSH'), subtitle: Text('Inahitaji Slipstream server na DNS/QUIC settings.'), trailing: Chip(label: Text('NEEDS CONFIG'))),
      const ListTile(dense: true, title: Text('VLESS / VMess / Trojan'), subtitle: Text('Kila moja inahitaji endpoint na credentials zake.'), trailing: Chip(label: Text('NEEDS CONFIG'))),
      const ListTile(dense: true, title: Text('WireGuard / OpenVPN'), subtitle: Text('Zinahitaji VPN peer keys au profile ya server husika.'), trailing: Chip(label: Text('NEEDS CONFIG'))),
    ]),
    const Text('WORKING ina maana SSH authentication na/au forwarding pamoja na jaribio la HTTPS vimefanikiwa. Port kuwa OPEN pekee si uthibitisho wa tunnel.', style: TextStyle(color: Colors.white60, fontSize: 12)),
  ]);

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
    length: 3,
    child: Scaffold(
      appBar: AppBar(title: const Text('ETUZA NETWORK SCANNER', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)), bottom: const TabBar(isScrollable: true, tabs: [Tab(icon: Icon(Icons.security), text: 'SSH Scan'), Tab(icon: Icon(Icons.radar), text: 'Port Scan'), Tab(icon: Icon(Icons.hub_outlined), text: 'Profiles')])),
      body: TabBarView(children: [sshScannerTab(), scannerTab(), profilesTab()]),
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
