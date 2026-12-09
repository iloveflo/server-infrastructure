# Server Rebuild & Migration Runbook

This runbook defines the end-to-end procedure for provisioning a replacement **Debian 13 (Trixie)** host and migrating workloads with minimal downtime and zero secrets stored in Git.

## Objectives
- **Reproducibility:** Rebuild the full host baseline without relying on ad-hoc shell history from the previous server.
- **Speed:** Provision a hardened Docker + Coolify-ready host in minutes.
- **Decoupled State:** Separate infrastructure provisioning from application data and secrets.
- **Zero-Trust Posture:** Never commit credentials, keys, or runtime dumps to version control.

---

## 1. Scope & Secret Boundary

This repository manages **host-level infrastructure configuration only**:
- Docker Engine & Compose plugin
- SSH daemon hardening
- Kernel hardening (`sysctl`)
- Portable IPv4/IPv6 firewall policy
- Tailscale & `cloudflared` packages
- Unattended security updates
- Automated host verification (`verify.sh`)

### Never Commit to Git
Store and transfer the following artifacts **out-of-band** (e.g., encrypted secret manager or secure transfer):
- Coolify `APP_KEY` and instance backups
- SSH private keys
- Cloudflare Tunnel tokens / credentials JSON
- Tailscale auth keys or node identity state
- Database passwords, API keys, Docker secrets, and `.env` files

---

## 2. Host Provisioning (New Server)

### Step 1 — Install Base OS
Provision a clean installation of:
```text
Debian 13 (Trixie)
```
Do **not** clone raw disk images, `/etc/ssh/sshd_config`, or `iptables` dumps from the legacy host.

### Step 2 — Clone Repository
On the new host:
```bash
git clone https://github.com/iloveflo/server-infrastructure.git
cd server-infrastructure
```

### Step 3 — Bootstrap Infrastructure
Run the automated provisioning script:
```bash
sudo ./bootstrap.sh
```
This installs and configures:
- Base system packages & `unattended-upgrades`
- Docker Engine & Docker Compose plugin
- Tailscale & `cloudflared` packages
- Key-only SSH policy (`ssh/policy.conf`)
- Kernel hardening (`sysctl/99-security-hardening.conf`)
- Avahi disabled (`UDP/5353` closed)
- Portable WAN firewall rules (`firewall/policy.sh`) persisted via `netfilter-persistent`

### Step 4 — Authenticate Tailscale
Register the new host as a **fresh Tailscale node** (do not copy machine identity files from the old server):
```bash
sudo tailscale up
```

### Step 5 — Configure Cloudflare Tunnel
`cloudflared` is installed by `bootstrap.sh`, while tunnel credentials are provisioned separately. Configure and start the tunnel service using your out-of-band tunnel token or credentials file.

---

## 3. Coolify Deployment Strategy

Choose the strategy that matches your recovery requirements:

### Option A — Clean Rebuild (Stateless / Git-Driven)
Recommended when workloads are stateless or backed by external/re-seedable storage:
```text
New Debian 13 Host ─▶ bootstrap.sh ─▶ Fresh Coolify ─▶ Redeploy Apps from Git
```
- Skip Coolify instance restore and legacy deployment history.
- Install a fresh Coolify instance, reconnect Git repositories, and configure environment variables directly.

### Option B — Stateful Migration (Full Coolify Restore)
Recommended when preserving existing Coolify projects, services, deployment history, and internal configuration:
1. Install the **exact same Coolify version** as the source host.
2. Restore the Coolify instance backup / transfer bundle.
3. Restore Coolify `APP_KEY` and Coolify SSH private keys securely out-of-band.

---

## 4. Database & Persistent Data Migration

Keep data migration decoupled from infrastructure setup so each service can be validated independently:

```text
New Host Baseline
├── Debian 13 (Trixie)
├── Docker + Hardening + Firewall
├── Tailscale + Cloudflare Tunnel
├── Coolify
└── Applications
      └── Migrate Databases / Volumes / Uploads (per service)
```

For each stateful service:
1. Provision or restore the target database/volume.
2. Verify application connectivity and data integrity before cutover.

---

## 5. Verification & Security Audit

### Internal Host Audit
Run the verification script on the new host:
```bash
sudo ./verify.sh
```
Confirm all checks pass for OS, SSH, Kernel (`ASLR`, `kptr_restrict`, `ptrace_scope`), Avahi, IPv4/IPv6 firewall rules, Docker, Tailscale, `cloudflared`, and `unattended-upgrades`.

### External Exposure Scan
From an external machine (outside the server's Tailscale/LAN), verify that Coolify management ports are unreachable on the WAN IP:
```bash
nmap -Pn -p 22,80,443,8000,8080,6001,6002 <SERVER_PUBLIC_IP>
```
Ports `8000`, `8080`, `6001`, and `6002` should report as `filtered` (dropped by `raw PREROUTING`).

---

## 6. Traffic Cutover & Decommissioning

Switch DNS / Cloudflare Tunnel routing to the new host **only after** confirming:
- [ ] `verify.sh` passes with no unexpected warnings
- [ ] Coolify dashboard is accessible via Tailscale
- [ ] Applications and databases are healthy
- [ ] Cloudflare Tunnel is active and serving traffic
- [ ] External `nmap` scan confirms WAN exposure is locked down

### Post-Cutover Cleanup
1. Keep the legacy server running briefly as a rollback safety net until stability is confirmed.
2. Remove the decommissioned node from the Tailscale admin console.
3. Power down / decommission the legacy server and retain any required archival backups.

---

## Core Principles
1. **Infrastructure is reproducible from Git.**
2. **Applications are redeployable from Git.**
3. **State and data are migrated selectively and deliberately.**
4. **Secrets never enter version control.**
