# Server Migration Runbook

## Before migration

### Coolify
- Create a successful instance backup.
- Store it outside the old server.
- Record the Coolify version.
- Preserve APP_KEY separately and securely.
- Preserve Coolify SSH private/public keys separately and securely.
- Consider Coolify server transfer/export/import functionality.

### Application data
- Back up databases.
- Back up Docker volumes.
- Back up bind-mounted persistent files.

### Infrastructure
- Keep this repository.
- Keep bootstrap.sh.
- Keep verify.sh.
- Keep SSH policy.
- Keep sysctl policy.
- Keep firewall policy.

### Secrets
Store separately and encrypted:
- APP_KEY
- Coolify SSH private keys
- Cloudflare Tunnel credentials
- Tailscale recovery/auth material if needed
- Database credentials
- Application secrets

Never commit secrets to Git.

## New server

1. Install fresh Debian 13.
2. Clone this repository.
3. Run `sudo ./bootstrap.sh`.
4. Authenticate the new Tailscale node manually.
5. Configure Cloudflare Tunnel credentials separately.
6. Install the same Coolify version as the source instance.
7. Restore Coolify backup/transfer bundle.
8. Restore APP_KEY securely.
9. Restore Coolify SSH keys securely.
10. Migrate application/database/volume data gradually.
11. Run `sudo ./verify.sh`.
12. Run external port scans.
13. Keep the old server until the new server is verified.
14. Remove the old node/credentials only after successful cutover.
