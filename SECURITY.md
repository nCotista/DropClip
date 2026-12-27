# Security Policy

DropClip is a **100% local-first, zero-cloud** peer-to-peer clipboard continuity and file transfer system. Security of the local LAN transport, pairing ceremony, OS secure key storage, and filesystem boundaries is treated as a P0 engineering invariant.

## Supported Versions

| Version | Supported | Notes |
|---|:---:|---|
| `1.0.x` (latest release) | Yes | Roll-forward security updates shipped via new `1.0.x` tags |
| `< 1.0.0` | No | Pre-release development snapshots |

## Reporting a Vulnerability

**Please do not open a public GitHub issue for security vulnerabilities.**

Report vulnerabilities privately through **GitHub Security Advisories**:
- <https://github.com/nCotista/DropClip/security/advisories/new>

Include:
1. Affected platform(s) (macOS, Windows, Android, iOS, or `/web` companion) and app version.
2. Protocol phase or component (`dropclip_protocol`, `dropclip_core`, `dropclip_clipboard`, `dropclip_transfer`, or native hooks).
3. Minimal reproduction steps or proof-of-concept test case (never include real personal keys or sensitive clipboard contents).

## Response Targets & Coordinated Disclosure

- **P0 (Critical):** Remote code execution, path traversal outside the destination root, authentication/mTLS bypass, PIN/key leakage, or wire eavesdropping — acknowledged and prioritized within **24 hours**.
- **P1 (High):** Denial-of-service, revocation bypass, or sensitive-clipboard-marker bypass — patched within **72 hours**.
- **Coordinated disclosure:** Please allow **7 days** for a roll-forward patch release before public disclosure.
- **Safe harbor:** Good-faith security testing on your own local devices/LAN that avoids data theft, service disruption to others, and premature public disclosure is authorized and appreciated.

## Core Security Invariants

For full threat modeling (STRIDE + CVSS v3.1), consult [`docs/04-THREAT-MODEL.md`](docs/04-THREAT-MODEL.md) and [`docs/01-PROTOCOL-SPEC.md`](docs/01-PROTOCOL-SPEC.md):
- **TLS 1.3 + ECDSA P-256 (`secp256r1`)** pinned by SPKI SHA-256 fingerprint.
- **Commit-then-Reveal SAS & Zero-PIN-on-Wire** (6-digit PIN is strictly an out-of-band local salt).
- **OS Secure Storage** (Keychain, Windows DPAPI, Android Keystore) for key wrapping — zero plaintext private keys on disk.
- **Sensitive Content Suppression** across macOS, Windows, and Android password-manager markers.
