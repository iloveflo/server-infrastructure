#!/usr/bin/env bash
set -Eeuo pipefail
trap 'echo "ERROR: line $LINENO: $BASH_COMMAND" >&2' ERR

BASE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

log() {
    printf '\n[%s] %s\n' "$(date '+%H:%M:%S')" "$*"
}

require_root() {
    [[ $EUID -eq 0 ]] || {
        echo "Run: sudo ./bootstrap.sh"
        exit 1
    }
}

assert_debian13() {
    . /etc/os-release
    [[ "${ID:-}" == "debian" && "${VERSION_CODENAME:-}" == "trixie" ]] || {
        echo "ERROR: requires Debian 13 (trixie)."
        echo "Detected: ${PRETTY_NAME:-unknown}"
        exit 1
    }
}

backup_once() {
    local file="$1"
    [[ -f "$file" ]] || return 0
    cp -a "$file" "${file}.backup.$(date +%Y%m%d-%H%M%S)"
}

install_base() {
    log "Installing base packages"
    export DEBIAN_FRONTEND=noninteractive
    apt-get update
    apt-get install -y --no-install-recommends \
        ca-certificates curl gnupg git openssh-server \
        iptables iptables-persistent netfilter-persistent \
        unattended-upgrades
}

install_docker() {
    log "Installing Docker Engine"

    install -m 0755 -d /etc/apt/keyrings

    if [[ ! -f /etc/apt/keyrings/docker.asc ]]; then
        curl -fsSL \
            https://download.docker.com/linux/debian/gpg \
            -o /etc/apt/keyrings/docker.asc
        chmod a+r /etc/apt/keyrings/docker.asc
    fi

    cat > /etc/apt/sources.list.d/docker.sources <<DOCKER
Types: deb
URIs: https://download.docker.com/linux/debian
Suites: trixie
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
DOCKER

    apt-get update
    apt-get install -y \
        docker-ce docker-ce-cli containerd.io \
        docker-buildx-plugin docker-compose-plugin

    systemctl enable --now docker
}

install_tailscale() {
    log "Installing Tailscale"

    install -m 0755 -d /usr/share/keyrings

    curl -fsSL \
        https://pkgs.tailscale.com/stable/debian/trixie.noarmor.gpg \
        -o /usr/share/keyrings/tailscale-archive-keyring.gpg

    chmod 0644 /usr/share/keyrings/tailscale-archive-keyring.gpg

    curl -fsSL \
        https://pkgs.tailscale.com/stable/debian/trixie.tailscale-keyring.list \
        -o /etc/apt/sources.list.d/tailscale.list

    apt-get update
    apt-get install -y tailscale
    systemctl enable --now tailscaled

    echo "Tailscale package installed; authentication intentionally not performed."
}

install_cloudflared() {
    log "Installing cloudflared"

    install -m 0755 -d /usr/share/keyrings

    curl -fsSL \
        https://pkg.cloudflare.com/cloudflare-main.gpg \
        -o /usr/share/keyrings/cloudflare-main.gpg

    chmod 0644 /usr/share/keyrings/cloudflare-main.gpg

    printf '%s\n' \
        'deb [signed-by=/usr/share/keyrings/cloudflare-main.gpg] https://pkg.cloudflare.com/cloudflared any main' \
        > /etc/apt/sources.list.d/cloudflared.list

    apt-get update
    apt-get install -y cloudflared

    echo "cloudflared installed; tunnel credentials intentionally not configured."
}

configure_ssh() {
    log "Applying SSH policy"

    backup_once /etc/ssh/sshd_config

    sed -i -E \
        '/^[[:space:]]*(PermitRootLogin|PasswordAuthentication|KbdInteractiveAuthentication|PubkeyAuthentication|X11Forwarding|PermitEmptyPasswords)[[:space:]]+/d' \
        /etc/ssh/sshd_config

    {
        cat "$BASE/ssh/policy.conf"
        printf '\n'
        cat /etc/ssh/sshd_config
    } > /tmp/sshd_config.new

    cat /tmp/sshd_config.new > /etc/ssh/sshd_config
    rm -f /tmp/sshd_config.new

    sshd -t
    systemctl enable ssh
    systemctl reload ssh
}

configure_sysctl() {
    log "Applying kernel hardening"

    install -d -m 0755 /etc/sysctl.d
    cp "$BASE/sysctl/99-security-hardening.conf" \
       /etc/sysctl.d/99-security-hardening.conf

    sysctl --system >/dev/null
}

disable_avahi() {
    log "Disabling Avahi if installed"
    systemctl disable --now avahi-daemon avahi-daemon.socket 2>/dev/null || true
}

configure_firewall() {
    log "Applying portable Coolify firewall policy"
    "$BASE/firewall/policy.sh"
}

enable_updates() {
    log "Enabling unattended security updates"
    systemctl enable --now unattended-upgrades
    systemctl enable apt-daily.timer apt-daily-upgrade.timer
}

verify() {
    log "Verifying bootstrap"

    echo
    echo "--- SSH ---"
    sshd -t
    sshd -T | grep -Ei \
        '^(permitrootlogin|passwordauthentication|kbdinteractiveauthentication|pubkeyauthentication|x11forwarding|permitemptypasswords)[[:space:]]+'

    echo
    echo "--- Kernel ---"
    printf 'kptr_restrict='
    cat /proc/sys/kernel/kptr_restrict
    printf 'ptrace_scope='
    cat /proc/sys/kernel/yama/ptrace_scope

    echo
    echo "--- Firewall ---"
    "$BASE/firewall/policy.sh"

    echo
    echo "--- Services ---"
    for s in docker ssh tailscaled netfilter-persistent unattended-upgrades; do
        printf '%-24s' "$s"
        systemctl is-active "$s" 2>/dev/null || true
    done
}

main() {
    require_root
    assert_debian13

    install_base
    install_docker
    install_tailscale
    install_cloudflared
    configure_ssh
    configure_sysctl
    disable_avahi
    configure_firewall
    enable_updates
    verify

    echo
    echo "============================================================"
    echo "BOOTSTRAP COMPLETE"
    echo "============================================================"
    echo "Secrets are NOT handled by this script."
}

main "$@"
