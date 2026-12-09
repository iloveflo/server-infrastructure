# Server Infrastructure

Portable, reproducible infrastructure-as-code blueprint for provisioning and hardening a **Debian 13 (Trixie) + Docker + Coolify** host.

Designed around a **zero-secrets-in-Git** and **minimal public attack surface** philosophy: public web traffic is routed through Cloudflare Tunnel, administrative access is isolated to Tailscale, and Coolify management ports are explicitly blocked on the WAN interface.

---

## Architecture & Traffic Flow

```text
Public Users ──▶ Cloudflare Edge ──▶ cloudflared (Tunnel) ──▶ Docker / Coolify Apps

Admin / Ops  ──▶ Tailscale Mesh  ──▶ tailscaled (VPN)     ──▶ SSH & Coolify UI (8000/8080/6001/6002)

WAN Interface (Direct Internet)
  └── TCP 8000, 8080, 6001, 6002 ──▶ DROPPED in iptables raw PREROUTING (IPv4 & IPv6)
```

### Key Design Decisions
- **Why `raw PREROUTING` for Firewall Rules:** Docker manipulates `filter` and `nat` chains (`DOCKER-USER` / port forwarding). Dropping Coolify's management and WebSocket ports (`8000`, `8080`, `6001`, `6002`) in the `raw PREROUTING` table guarantees packets from the WAN interface are discarded before connection tracking or Docker NAT rules can expose them.
- **Portable Interface Detection:** `firewall/policy.sh` dynamically detects the default IPv4 and IPv6 WAN interfaces via `ip route show default` instead of hardcoding `eth0` or `ens3`.
- **Coolify-Compatible SSH Hardening:** `PermitRootLogin prohibit-password` is intentionally set because Coolify manages the local host over SSH using an SSH key. Password, keyboard-interactive, empty-password logins, and X11 forwarding are all disabled.
- **Zero Secrets in Repository:** All credentials (Tailscale auth keys, Cloudflare Tunnel tokens, Coolify `APP_KEY`, SSH private keys, database passwords, `.env` files) are excluded via `.gitignore` and provisioned out-of-band.

---

## Repository Structure

```text
.
├── bootstrap.sh                     # Idempotent host provisioning & hardening script
├── verify.sh                        # Post-bootstrap security & service audit script
├── firewall/
│   └── policy.sh                    # Portable IPv4/IPv6 WAN port-drop rules (raw PREROUTING)
├── ssh/
│   └── policy.conf                  # Key-only SSH daemon policy
├── sysctl/
│   └── 99-security-hardening.conf   # Kernel hardening (kptr_restrict, ptrace_scope)
├── docker/
│   └── daemon.json                  # Docker log rotation config (json-file, 10m x 3)
├── MIGRATION.md                     # Detailed server rebuild & migration runbook (Vietnamese)
├── SECRETS-DO-NOT-COMMIT.txt        # Reminder of excluded sensitive artifacts
└── .gitignore                       # Blocks .env, keys, tokens, backups, and runtime data
```

---

## What `bootstrap.sh` Provisions

Running `sudo ./bootstrap.sh` on a fresh **Debian 13 (Trixie)** server executes the following stages:

1. **Pre-flight Checks:** Verifies `root` privileges and confirms the OS is Debian 13 (`trixie`).
2. **Base Packages:** Installs `ca-certificates`, `curl`, `gnupg`, `git`, `openssh-server`, `iptables`, `iptables-persistent`, `netfilter-persistent`, and `unattended-upgrades`.
3. **Docker Engine:** Configures Docker's official Debian Trixie APT repository and installs `docker-ce`, `docker-ce-cli`, `containerd.io`, `docker-buildx-plugin`, and `docker-compose-plugin`.
4. **Tailscale & `cloudflared`:** Installs both packages from their official repositories without performing authentication or storing credentials.
5. **SSH Hardening:** Backs up `/etc/ssh/sshd_config`, prepends `ssh/policy.conf`, validates syntax with `sshd -t`, and reloads `ssh`.
6. **Kernel Hardening:** Installs `sysctl/99-security-hardening.conf` to `/etc/sysctl.d/` (`kernel.kptr_restrict = 1`, `kernel.yama.ptrace_scope = 1`) and reloads `sysctl`.
7. **Service Surface Reduction:** Disables `avahi-daemon` and `avahi-daemon.socket` (closes mDNS `UDP/5353`).
8. **Firewall Policy:** Executes `firewall/policy.sh` and persists rules with `netfilter-persistent save`.
9. **Unattended Security Updates:** Enables `unattended-upgrades` along with `apt-daily.timer` and `apt-daily-upgrade.timer`.

> **Note:** A Docker logging policy (`docker/daemon.json`) is included in the repository to prevent container logs from exhausting disk space (`max-size: 10m`, `max-file: 3`). Copy it to `/etc/docker/daemon.json` and restart Docker if you want to enforce it on the host.

---

## Verification (`verify.sh`)

Run `sudo ./verify.sh` after provisioning (or after any host maintenance) to audit:

- **OS:** Confirms Debian 13 (`trixie`).
- **SSH:** Validates `sshd -t` and effective `sshd -T` settings (`without-password`, no password/keyboard-interactive auth, no X11 forwarding).
- **Kernel:** Verifies `randomize_va_space=2` (ASLR), `kptr_restrict=1`, and `ptrace_scope=1`.
- **Avahi:** Confirms `avahi-daemon` is inactive and `UDP/5353` is closed.
- **Firewall:** Confirms IPv4 and IPv6 `raw PREROUTING` `DROP` rules for ports `8000`, `8080`, `6001`, `6002` and checks `netfilter-persistent`.
- **Docker:** Verifies Docker service is active and TCP API ports (`2375`, `2376`) are not exposed.
- **Networking & Updates:** Checks `tailscaled`, `cloudflared`, and `unattended-upgrades` service states.

---

## Rebuild & Deployment Order

For full step-by-step instructions, see [MIGRATION.md](./MIGRATION.md).

1. Provision a fresh **Debian 13 (Trixie)** server.
2. Clone this repository and run:
   ```bash
   sudo ./bootstrap.sh
   ```
3. Authenticate the new node on Tailscale (`sudo tailscale up`).
4. Configure Cloudflare Tunnel (`cloudflared`) credentials separately.
5. Install Coolify (matching the target version if restoring a backup).
6. Restore Coolify backup, `APP_KEY`, and SSH keys securely (out-of-band).
7. Migrate application databases, volumes, and `.env` files separately.
8. Run the verification script:
   ```bash
   sudo ./verify.sh
   ```
9. Validate external exposure from an outside network (e.g., `nmap`) before switching DNS/traffic.

---

## Security Policy: Never Store Here

This repository must **never** contain:
- Coolify `APP_KEY` or instance backups
- SSH private keys
- Cloudflare Tunnel tokens or credentials
- Tailscale auth keys or machine state
- Database passwords, API keys, Docker secrets, or `.env` files
- Raw `iptables` dumps or `/etc/ssh/sshd_config` copies from a live host
