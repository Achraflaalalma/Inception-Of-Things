#!/bin/bash
# p3: Docker + kubectl + k3d, then Argo CD deploying the app from GitHub into "dev"
set -euo pipefail

CLUSTER_NAME="dev-cluster"
ARGOCD_NAMESPACE="argocd"
DEV_NAMESPACE="dev"
APP_NAME="playground"
APP_PORT="8888"        # localhost:8888 -> NodePort 30888 of the app Service
ARGOCD_PORT="8080"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"

echo "Installing dependencies..."
sudo apt-get update
sudo apt-get install -y docker.io curl ca-certificates

echo "Starting Docker..."
sudo systemctl enable --now docker

echo "Adding user to docker group..."
sudo usermod -aG docker "$USER"

if ! docker ps >/dev/null 2>&1; then
    if [ -n "${IOT_DOCKER_REEXEC:-}" ]; then
        echo "Error: Docker is still not reachable" >&2
        exit 1
    fi
    echo "Re-executing script with docker group..."
    export IOT_DOCKER_REEXEC=1
    exec sg docker "bash '$SCRIPT_DIR/install.sh'"
fi

echo "Installing kubectl..."
if ! command -v kubectl >/dev/null 2>&1; then
    ARCH="$(dpkg --print-architecture)"
    curl -LO "https://dl.k8s.io/release/$(curl -Ls https://dl.k8s.io/release/stable.txt)/bin/linux/$ARCH/kubectl"
    sudo install -m 0755 kubectl /usr/local/bin/kubectl
    rm -f kubectl
fi

echo "Installing k3d..."
if ! command -v k3d >/dev/null 2>&1; then
    curl -s https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | bash
fi

echo "Creating k3d cluster..."
if ! k3d cluster list | grep -q "^${CLUSTER_NAME} "; then
    k3d cluster create "$CLUSTER_NAME" --servers 1 --agents 0 --no-lb --api-port 6550 \
        -p "${APP_PORT}:30888@server:0:direct"
else
    echo "Cluster already exists: $CLUSTER_NAME (starting it if stopped)"
    k3d cluster start "$CLUSTER_NAME"
fi

k3d kubeconfig merge "$CLUSTER_NAME" --kubeconfig-switch-context
until kubectl get nodes >/dev/null 2>&1; do
    sleep 2    # API not ready yet (fresh or restarted cluster)
done

echo "Creating namespaces..."
kubectl create namespace "$ARGOCD_NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace "$DEV_NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -

echo "Installing Argo CD..."
kubectl apply --server-side -n "$ARGOCD_NAMESPACE" \
    -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

kubectl rollout status deployment/argocd-server -n "$ARGOCD_NAMESPACE" --timeout=300s

echo "Applying Argo CD application..."
kubectl apply -f "$ROOT_DIR/confs/application.yaml"

echo "Waiting for Argo CD to deploy the app in $DEV_NAMESPACE..."
until kubectl get deployment "$APP_NAME" -n "$DEV_NAMESPACE" >/dev/null 2>&1; do
    sleep 5
done
kubectl rollout status deployment/"$APP_NAME" -n "$DEV_NAMESPACE" --timeout=300s

echo "Starting Argo CD port-forward..."
pkill -f "kubectl port-forward svc/argocd-server" 2>/dev/null || true
kubectl port-forward svc/argocd-server -n "$ARGOCD_NAMESPACE" "${ARGOCD_PORT}:443" >/dev/null 2>&1 &
sleep 2

ARGO_PASS="$(kubectl -n "$ARGOCD_NAMESPACE" get secret argocd-initial-admin-secret \
    -o jsonpath="{.data.password}" | base64 -d)"

echo ""
echo "====================================="
echo "Argo CD UI: https://localhost:${ARGOCD_PORT}"
echo "Username:   admin"
echo "Password:   $ARGO_PASS"
echo "App:        curl http://localhost:${APP_PORT}/"
echo "====================================="
