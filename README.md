# ETUZA NETWORK SCANNER

Standalone Flutter Android app for authorized network diagnostics.

## MVP features
- TCP port diagnostics with OPEN, CLOSED, FILTERED and UNKNOWN results.
- UDP probes report RESPONDED or UNKNOWN. No UDP response does not prove a port is closed.
- User-controlled host and port range (1–65535), small concurrent batches, progress and cancel.
- Generated, paginated catalogue of up to 1,000,000 profile variants. These are combinations/templates, not one million distinct protocol standards.
- Families include DNSTT + SSH, Slipstream + SSH, DNS tunnel, SSH, HTTP(S) CONNECT, SOCKS5, TLS, WebSocket, QUIC, V2Ray/Xray, WireGuard and OpenVPN.

## Limitations
- This MVP scans only the host explicitly entered by the user; it does not silently discover or scan networks.
- Use only on systems you own or have explicit permission to test.
- Port status alone cannot prove a tunnel works. Real recommendations need endpoint-specific adapters, valid user-supplied configuration/credentials, protocol handshakes and end-to-end data tests.
- Catalogue entries are templates; unsupported entries are not claimed to be tested or working.
- Full port scans can take time and consume data. Start with a narrow range.

## Build APK
Open the Actions tab, select Build ETUZA Network Scanner APK, and run the workflow. Download the APK artifact from the completed run. This is a test build; production distribution requires a protected release signing key stored as GitHub Actions secrets.
