enum ProtocolSupport { catalogOnly, needsServer, androidEngineRequired }

class ProtocolInfo {
  final String name;
  final String family;
  final String transport;
  final String requirement;
  final ProtocolSupport support;

  const ProtocolInfo(this.name, this.family, this.transport, this.requirement,
      {this.support = ProtocolSupport.needsServer});
}

// Curated standards/implementations, not a claim that every entry is installed
// or can be detected from an arbitrary mobile-data connection.
const protocolRegistry = <ProtocolInfo>[
  ProtocolInfo('DNS (RFC 1035)', 'DNS', 'UDP/TCP', 'DNS resolver that accepts queries'),
  ProtocolInfo('DoT', 'DNS privacy', 'TCP/TLS', 'Resolver with DNS-over-TLS'),
  ProtocolInfo('DoH', 'DNS privacy', 'HTTPS', 'Resolver URL and TLS validation'),
  ProtocolInfo('DoQ', 'DNS privacy', 'QUIC', 'Resolver with DNS-over-QUIC'),
  ProtocolInfo('DoH3', 'DNS privacy', 'HTTP/3', 'Resolver supporting HTTP/3'),
  ProtocolInfo('DNSTT', 'DNS tunnel', 'DNS/UDP', 'DNSTT server, public key and resolver'),
  ProtocolInfo('iodine', 'DNS tunnel', 'DNS/UDP', 'iodine server and shared secret'),
  ProtocolInfo('dns2tcp', 'DNS tunnel', 'DNS/UDP', 'dns2tcp server and configuration'),
  ProtocolInfo('DNSCat2', 'DNS tunnel', 'DNS', 'DNSCat2 server and session'),
  ProtocolInfo('Slipstream', 'DNS tunnel', 'DNS/QUIC', 'Compatible Slipstream server'),
  ProtocolInfo('SSH', 'Secure shell', 'TCP', 'SSH server and valid account/key'),
  ProtocolInfo('SSH over WebSocket', 'Secure shell', 'WS/WSS', 'WebSocket-to-SSH gateway'),
  ProtocolInfo('SSH over TLS', 'Secure shell', 'TLS/TCP', 'TLS wrapper and SSH server'),
  ProtocolInfo('HTTP CONNECT', 'HTTP proxy', 'TCP/HTTP', 'HTTP proxy accepting CONNECT'),
  ProtocolInfo('HTTPS proxy', 'HTTP proxy', 'TLS', 'HTTPS proxy and credentials'),
  ProtocolInfo('SOCKS4', 'Proxy', 'TCP', 'SOCKS4 proxy'),
  ProtocolInfo('SOCKS5', 'Proxy', 'TCP/UDP', 'SOCKS5 proxy and optional credentials'),
  ProtocolInfo('Shadowsocks', 'Encrypted proxy', 'TCP/UDP', 'Compatible Shadowsocks server and method'),
  ProtocolInfo('Shadowsocks 2022', 'Encrypted proxy', 'TCP/UDP', 'SS2022 server and key material'),
  ProtocolInfo('VMess', 'Proxy protocol', 'TCP', 'V2Ray-compatible server and UUID'),
  ProtocolInfo('VLESS', 'Proxy protocol', 'TCP', 'Xray-compatible server and UUID'),
  ProtocolInfo('Trojan', 'Proxy protocol', 'TLS/TCP', 'Trojan server and password'),
  ProtocolInfo('Trojan-Go', 'Proxy protocol', 'TLS/TCP', 'Trojan-Go server and password'),
  ProtocolInfo('WireGuard', 'VPN', 'UDP', 'Peer keys and WireGuard server'),
  ProtocolInfo('OpenVPN', 'VPN', 'UDP/TCP', 'OpenVPN profile and server'),
  ProtocolInfo('IKEv2/IPsec', 'VPN', 'UDP', 'IKEv2 gateway and credentials'),
  ProtocolInfo('L2TP/IPsec', 'VPN', 'UDP', 'L2TP/IPsec gateway and credentials'),
  ProtocolInfo('PPTP', 'Legacy VPN', 'TCP/GRE', 'PPTP server; legacy/insecure'),
  ProtocolInfo('OpenConnect', 'VPN', 'TLS/DTLS', 'Compatible VPN gateway and profile'),
  ProtocolInfo('SSTP', 'VPN', 'HTTPS', 'SSTP server and credentials'),
  ProtocolInfo('SoftEther', 'VPN', 'TCP/UDP', 'SoftEther server and profile'),
  ProtocolInfo('Hysteria 2', 'Proxy/VPN', 'QUIC/UDP', 'Hysteria2 server and auth'),
  ProtocolInfo('TUIC', 'Proxy/VPN', 'QUIC/UDP', 'TUIC server and UUID/password'),
  ProtocolInfo('NaiveProxy', 'Proxy', 'HTTPS', 'NaiveProxy server and credentials'),
  ProtocolInfo('Brook', 'Proxy', 'TCP/UDP', 'Brook server and password'),
  ProtocolInfo(' juicity', 'Proxy/VPN', 'QUIC/UDP', 'Juicity server and credentials'),
  ProtocolInfo('Reality (Xray)', 'Transport security', 'TLS/TCP', 'Xray server and Reality parameters'),
  ProtocolInfo('WebSocket', 'Transport', 'TCP/HTTP', 'WebSocket endpoint; not a tunnel by itself'),
  ProtocolInfo('HTTP/2', 'Transport', 'TCP/TLS', 'HTTP/2 endpoint; not a tunnel by itself'),
  ProtocolInfo('HTTP/3', 'Transport', 'QUIC', 'HTTP/3 endpoint; not a tunnel by itself'),
  ProtocolInfo('QUIC', 'Transport', 'UDP', 'QUIC endpoint; not a tunnel by itself'),
  ProtocolInfo('TLS', 'Transport security', 'TCP', 'TLS service; not a tunnel by itself'),
  ProtocolInfo('DTLS', 'Transport security', 'UDP', 'DTLS service and compatible client'),
  ProtocolInfo('WireGuard over WebSocket', 'Encapsulation', 'WS/UDP', 'Compatible gateway and client engine'),
  ProtocolInfo('OpenVPN over TCP', 'VPN', 'TCP', 'OpenVPN TCP server and profile'),
  ProtocolInfo('OpenVPN over SSL', 'VPN', 'TLS/TCP', 'OpenVPN plus SSL wrapper'),
  ProtocolInfo('DNSTT + SSH', 'Combined tunnel', 'DNS + SSH', 'DNSTT and SSH servers plus keys'),
  ProtocolInfo('Slipstream + SSH', 'Combined tunnel', 'DNS/QUIC + SSH', 'Slipstream and SSH servers'),
  ProtocolInfo('VLESS + WebSocket + TLS', 'Combined proxy', 'WSS', 'Xray server, UUID and TLS domain'),
  ProtocolInfo('VLESS + REALITY', 'Combined proxy', 'TCP/TLS', 'Xray server and Reality parameters'),
  ProtocolInfo('VMess + WebSocket + TLS', 'Combined proxy', 'WSS', 'V2Ray server, UUID and TLS domain'),
  ProtocolInfo('Trojan + WebSocket', 'Combined proxy', 'WSS', 'Trojan gateway and credentials'),
  ProtocolInfo('Shadowsocks + WebSocket', 'Combined proxy', 'WS/WSS', 'Compatible WS plugin and server'),
  ProtocolInfo('SSH + SOCKS5', 'Combined tunnel', 'TCP', 'SSH server and local SOCKS forwarding'),
  ProtocolInfo('SSH + HTTP proxy', 'Combined tunnel', 'TCP', 'SSH server and HTTP proxy forwarding'),
  ProtocolInfo('ICMP tunnel', 'Experimental tunnel', 'ICMP', 'Permitted ICMP tunnel endpoint; often blocked'),
  ProtocolInfo('GRE', 'Encapsulation', 'IP protocol 47', 'GRE-capable gateway'),
  ProtocolInfo('SCTP', 'Transport', 'SCTP', 'SCTP endpoint and OS support'),
  ProtocolInfo('MPTCP', 'Transport', 'TCP', 'MPTCP-capable endpoints and kernel support'),
  ProtocolInfo('Rathole', 'Reverse tunnel', 'TCP/UDP', 'Rathole client/server configuration'),
  ProtocolInfo('FRP', 'Reverse tunnel', 'TCP/UDP', 'FRP client/server configuration'),
  ProtocolInfo('Chisel', 'Reverse tunnel', 'HTTP/WS', 'Chisel server and authentication'),
  ProtocolInfo('gost', 'Proxy/tunnel', 'TCP/UDP', 'GOST server and supported chain'),
  ProtocolInfo('Tailscale', 'Overlay VPN', 'WireGuard/UDP', 'Tailnet enrollment and node authorization'),
  ProtocolInfo('ZeroTier', 'Overlay VPN', 'UDP', 'Network ID and authorized membership'),
  ProtocolInfo('Nebula', 'Overlay VPN', 'UDP', 'Nebula CA, certificates and lighthouse'),
  ProtocolInfo('Headscale', 'Overlay VPN', 'WireGuard/UDP', 'Headscale control server and enrollment'),
];
