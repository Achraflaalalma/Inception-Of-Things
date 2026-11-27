#!/bin/bash
# K3s in agent mode, joining the server at 192.168.56.110
set -euo pipefail

NODE_IP="192.168.56.111"
SERVER_IP="192.168.56.110"

IFACE="$(ip -o -4 addr show | awk -v ip="$NODE_IP" 'index($4, ip "/") == 1 {print $2; exit}')"
if [ -z "$IFACE" ]; then
    echo "Error: no interface has $NODE_IP" >&2
    exit 1
fi

command -v curl >/dev/null || { apt-get update && apt-get install -y curl; }

echo "Waiting for the K3s server API..."
until timeout 2 bash -c "cat < /dev/null > /dev/tcp/$SERVER_IP/6443" 2>/dev/null; do
    sleep 2
done

curl -sfL https://get.k3s.io | \
    K3S_URL="https://$SERVER_IP:6443" \
    K3S_TOKEN="$K3S_TOKEN" \
    INSTALL_K3S_EXEC="agent --node-ip=$NODE_IP --flannel-iface=$IFACE" \
    sh -

echo "K3s agent ready on $NODE_IP ($IFACE)"
