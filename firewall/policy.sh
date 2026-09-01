#!/usr/bin/env bash
set -euo pipefail

WAN_IF="$(ip -4 route show default | awk 'NR==1 {print $5}')"

if [[ -z "${WAN_IF}" ]]; then
    echo "ERROR: cannot determine default IPv4 interface." >&2
    exit 1
fi

for p in 8000 8080 6001 6002; do
    iptables -t raw -C PREROUTING \
        -i "$WAN_IF" -p tcp --dport "$p" -j DROP 2>/dev/null || \
    iptables -t raw -I PREROUTING \
        -i "$WAN_IF" -p tcp --dport "$p" -j DROP
done

WAN6_IF="$(ip -6 route show default 2>/dev/null | awk 'NR==1 {print $5}')"

if [[ -n "${WAN6_IF}" ]] && ip6tables -t raw -L PREROUTING >/dev/null 2>&1; then
    for p in 8000 8080 6001 6002; do
        ip6tables -t raw -C PREROUTING \
            -i "$WAN6_IF" -p tcp --dport "$p" -j DROP 2>/dev/null || \
        ip6tables -t raw -I PREROUTING \
            -i "$WAN6_IF" -p tcp --dport "$p" -j DROP
    done
fi

netfilter-persistent save
