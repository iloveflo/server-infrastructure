# Server Infrastructure

Portable rebuild blueprint for a Debian 13 + Docker + Coolify host.

## Contains
- SSH policy
- Kernel hardening
- Portable firewall policy
- Docker installation
- Tailscale installation
- cloudflared installation
- unattended security updates
- verification scripts
- migration documentation

## Never store here
- Coolify APP_KEY
- Coolify SSH private keys
- Cloudflare credentials/tokens
- Tailscale auth credentials
- database passwords
- application .env files
- Docker secrets

## Portability

The firewall policy detects the default network interface automatically.

Do NOT copy the old host's complete:
- iptables dump
- network state
- sshd_config
- Docker runtime state

The bootstrap script recreates the intended policy on the new machine.

## Coolify SSH policy

PermitRootLogin prohibit-password is intentional because Coolify localhost management uses SSH with a key. Password authentication remains disabled.

## Rebuild order

1. Fresh Debian 13
2. Clone repository
3. Run `sudo ./bootstrap.sh`
4. Authenticate the NEW Tailscale node
5. Configure/restore Cloudflare Tunnel credentials separately
6. Install the SAME Coolify version
7. Restore Coolify instance backup / transfer bundle
8. Restore APP_KEY securely
9. Restore Coolify SSH keys securely
10. Migrate application databases, volumes and files separately
11. Run `sudo ./verify.sh`
12. Validate external exposure
