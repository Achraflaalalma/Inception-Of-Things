#!/bin/bash
# K3s in server (controller) mode, bound to the private network IP
set -euo pipefail

NODE_IP="192.168.56.110"

# Interface name differs between distros (eth1, ens6, ...): find it by IP
IFACE="$(ip -o -4 addr show | awk -v ip="$NODE_IP" 'index($4, ip "/") == 1 {print $2; exit}')"
if [ -z "$IFACE" ]; then
    echo "Error: no interface has $NODE_IP" >&2
    exit 1
fi

command -v curl >/dev/null || { apt-get update && apt-get install -y curl; }

curl -sfL https://get.k3s.io | \
    K3S_TOKEN="$K3S_TOKEN" \
    INSTALL_K3S_EXEC="server --node-ip=$NODE_IP --flannel-iface=$IFACE --write-kubeconfig-mode=644" \
    sh -

until kubectl get nodes >/dev/null 2>&1; do
    sleep 2
done

echo "K3s server ready on $NODE_IP ($IFACE)"
