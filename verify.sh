#!/usr/bin/env bash
set -u

ok()   { echo "✅ $1"; }
warn() { echo "⚠️ $1"; }

WAN_IF="$(ip -4 route show default | awk 'NR==1 {print $5}')"
WAN6_IF="$(ip -6 route show default 2>/dev/null | awk 'NR==1 {print $5}')"

echo "============================================================"
echo " SERVER INFRASTRUCTURE VERIFICATION"
echo "============================================================"

echo
echo "[OS]"
grep -q 'VERSION_CODENAME=trixie' /etc/os-release \
    && ok "Debian 13 / Trixie" \
    || warn "Not Debian 13 / Trixie"

echo
echo "[SSH]"
sshd -t 2>/dev/null && ok "sshd syntax valid" || warn "sshd syntax invalid"
sshd -T 2>/dev/null | grep -q '^permitrootlogin without-password$' \
    && ok "Coolify-compatible root key-only SSH" \
    || warn "Unexpected PermitRootLogin"
sshd -T 2>/dev/null | grep -q '^passwordauthentication no$' \
    && ok "Password authentication disabled" \
    || warn "Password authentication enabled"
sshd -T 2>/dev/null | grep -q '^kbdinteractiveauthentication no$' \
    && ok "Keyboard-interactive disabled" \
    || warn "Keyboard-interactive enabled"
sshd -T 2>/dev/null | grep -q '^x11forwarding no$' \
    && ok "X11 forwarding disabled" \
    || warn "X11 forwarding enabled"

echo
echo "[KERNEL]"
[ "$(cat /proc/sys/kernel/randomize_va_space 2>/dev/null)" = "2" ] \
    && ok "ASLR=2" || warn "ASLR != 2"
[ "$(cat /proc/sys/kernel/kptr_restrict 2>/dev/null)" = "1" ] \
    && ok "kptr_restrict=1" || warn "kptr_restrict != 1"
[ "$(cat /proc/sys/kernel/yama/ptrace_scope 2>/dev/null)" = "1" ] \
    && ok "ptrace_scope=1" || warn "ptrace_scope != 1"

echo
echo "[AVAHI]"
systemctl is-active --quiet avahi-daemon 2>/dev/null \
    && warn "Avahi active" \
    || ok "Avahi inactive"
ss -lunp 2>/dev/null | grep -qE '(:5353[[:space:]]|avahi-daemon)' \
    && warn "UDP/5353 listening" \
    || ok "UDP/5353 closed"

echo
echo "[FIREWALL]"
if [[ -n "$WAN_IF" ]]; then
    for p in 8000 8080 6001 6002; do
        iptables -t raw -C PREROUTING -i "$WAN_IF" \
            -p tcp --dport "$p" -j DROP 2>/dev/null \
            && ok "IPv4 $WAN_IF TCP/$p DROP" \
            || warn "IPv4 TCP/$p DROP missing"
    done
else
    warn "No IPv4 default interface"
fi

if [[ -n "$WAN6_IF" ]]; then
    for p in 8000 8080 6001 6002; do
        ip6tables -t raw -C PREROUTING -i "$WAN6_IF" \
            -p tcp --dport "$p" -j DROP 2>/dev/null \
            && ok "IPv6 $WAN6_IF TCP/$p DROP" \
            || warn "IPv6 TCP/$p DROP missing"
    done
fi

systemctl is-enabled --quiet netfilter-persistent 2>/dev/null \
    && ok "netfilter-persistent enabled" \
    || warn "netfilter-persistent not enabled"

echo
echo "[DOCKER]"
systemctl is-active --quiet docker \
    && ok "Docker active" || warn "Docker inactive"

ss -lntp 2>/dev/null | grep -qE ':(2375|2376)[[:space:]]' \
    && warn "Docker TCP API listening" \
    || ok "Docker TCP API not listening"

echo
echo "[TAILSCALE / CLOUDFLARE]"
systemctl is-active --quiet tailscaled \
    && ok "Tailscale active" || warn "Tailscale inactive"

systemctl is-active --quiet cloudflared \
    && ok "cloudflared active" || echo "ℹ️ cloudflared not configured"

echo
echo "[UPDATES]"
systemctl is-active --quiet unattended-upgrades \
    && ok "unattended-upgrades active" \
    || warn "unattended-upgrades inactive"

echo
echo "============================================================"
echo "VERIFY COMPLETE"
echo "============================================================"
