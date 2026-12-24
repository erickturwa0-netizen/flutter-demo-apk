# ETUZA NETWORK SCANNER

Standalone Flutter Android app for authorized network diagnostics.

## MVP features
- TCP port diagnostics with OPEN, CLOSED, FILTERED and UNKNOWN results.
- UDP probes report RESPONDED or UNKNOWN. No UDP response does not prove a port is closed.
- User-controlled host and port range (1–65535), small concurrent batches, progress and cancel.
- Curated, searchable protocol/tunnel registry with 60+ named standards and implementations across DNS, SSH, proxies, VPNs, QUIC, WebSocket, overlay and reverse tunnels.
- Registry entries state their required server/configuration. They are not falsely marked as working merely because a port is open.

## Limitations
- This build still scans only the host explicitly entered by the user; automatic mobile-network discovery is not implemented yet.
- The protocol registry is a catalogue, not 60+ bundled tunnel engines. Actual tunnel use requires compatible Android engines, server endpoints, keys/configuration and protocol-specific end-to-end tests.
- There is no single API containing every protocol. The registry is extensible; obscure, proprietary and future protocols cannot be guaranteed.
- Use only on systems you own or have explicit permission to test.
- Port status alone cannot prove a tunnel works. Real recommendations need endpoint-specific adapters, valid user-supplied configuration/credentials, protocol handshakes and end-to-end data tests.
- Catalogue entries are templates; unsupported entries are not claimed to be tested or working.
- Full port scans can take time and consume data. Start with a narrow range.

## Build APK
Open the Actions tab, select Build ETUZA Network Scanner APK, and run the workflow. Download the APK artifact from the completed run. This is a test build; production distribution requires a protected release signing key stored as GitHub Actions secrets.
