#!/bin/bash
# K3s server + the 3 apps and their Ingress (manifests copied to /tmp/confs)
set -euo pipefail

NODE_IP="192.168.56.110"
CONFS_DIR="/tmp/confs"

IFACE="$(ip -o -4 addr show | awk -v ip="$NODE_IP" 'index($4, ip "/") == 1 {print $2; exit}')"
if [ -z "$IFACE" ]; then
    echo "Error: no interface has $NODE_IP" >&2
    exit 1
fi

command -v curl >/dev/null || { apt-get update && apt-get install -y curl; }

curl -sfL https://get.k3s.io | \
    INSTALL_K3S_EXEC="server --node-ip=$NODE_IP --flannel-iface=$IFACE --write-kubeconfig-mode=644" \
    sh -

until kubectl get nodes >/dev/null 2>&1; do
    sleep 2
done

echo "Deploying the apps..."
kubectl apply -f "$CONFS_DIR"
kubectl wait --for=condition=Available deployment --all --timeout=300s

kubectl get all
echo "Apps ready: curl -H 'Host: app1.com' $NODE_IP"
