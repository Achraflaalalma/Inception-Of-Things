#!/bin/bash
# Bonus: p3 setup, but Argo CD pulls the app from a local GitLab (namespace "gitlab").
# Separate cluster and ports from p3, so both can be shown:
#   GitLab http://localhost:8081 | Argo CD https://localhost:8082 | app http://localhost:8889
set -euo pipefail

CLUSTER_NAME="bonus-cluster"
GITLAB_PORT="8081"     # must match external_url in confs/gitlab.yaml
ARGOCD_PORT="8082"
APP_PORT="8889"        # -> NodePort 30888 of the app Service
APP_NAME="playground"
PROJECT_PATH="alaalalm-iot"

GITLAB_URL="http://localhost:${GITLAB_PORT}"
REPO_URL="${GITLAB_URL}/root/${PROJECT_PATH}.git"
GITLAB_PF_PID="/tmp/bonus-gitlab-port-forward.pid"
ARGOCD_PF_PID="/tmp/bonus-argocd-port-forward.pid"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFS_DIR="$(dirname "$SCRIPT_DIR")/confs"

info() { echo ""; echo "=> $1"; }

# Runs "kubectl port-forward" in the background, replacing a previous one
port_forward() { # <pid-file> <namespace> <service> <local:remote>
    if [ -f "$1" ]; then
        kill "$(cat "$1")" 2>/dev/null || true
    fi
    kubectl port-forward -n "$2" "svc/$3" "$4" >"${1%.pid}.log" 2>&1 &
    echo $! > "$1"
}

# -----------------------------
# Host tools
# -----------------------------

info "Installing host dependencies"
sudo apt-get update
sudo apt-get install -y docker.io curl git ca-certificates openssl
sudo systemctl enable --now docker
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

if ! command -v kubectl >/dev/null 2>&1; then
    info "Installing kubectl"
    ARCH="$(dpkg --print-architecture)"
    curl -LO "https://dl.k8s.io/release/$(curl -Ls https://dl.k8s.io/release/stable.txt)/bin/linux/$ARCH/kubectl"
    sudo install -m 0755 kubectl /usr/local/bin/kubectl
    rm -f kubectl
fi

if ! command -v k3d >/dev/null 2>&1; then
    info "Installing k3d"
    curl -s https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | bash
fi

# -----------------------------
# Cluster + namespaces
# -----------------------------

info "Creating k3d cluster: $CLUSTER_NAME"
if ! k3d cluster list | grep -q "^${CLUSTER_NAME} "; then
    k3d cluster create "$CLUSTER_NAME" --servers 1 --agents 0 --no-lb --api-port 6551 \
        -p "${APP_PORT}:30888@server:0:direct"
else
    echo "Cluster already exists: $CLUSTER_NAME (starting it if stopped)"
    k3d cluster start "$CLUSTER_NAME"
fi
k3d kubeconfig merge "$CLUSTER_NAME" --kubeconfig-switch-context
until kubectl get nodes >/dev/null 2>&1; do
    sleep 2    # API not ready yet (fresh or restarted cluster)
done

for ns in argocd dev gitlab; do
    kubectl create namespace "$ns" --dry-run=client -o yaml | kubectl apply -f -
done

# -----------------------------
# Argo CD + GitLab (installed in parallel, GitLab takes several minutes)
# -----------------------------

info "Installing Argo CD"
kubectl apply --server-side -n argocd \
    -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

info "Installing GitLab"
if ! kubectl get secret gitlab-root -n gitlab >/dev/null 2>&1; then
    kubectl create secret generic gitlab-root -n gitlab \
        --from-literal=password="$(openssl rand -hex 16)"
fi
kubectl apply -f "$CONFS_DIR/gitlab.yaml"

kubectl rollout status deployment/argocd-server -n argocd --timeout=300s
echo "Waiting for GitLab (first start takes 5-10 minutes)..."
kubectl rollout status deployment/gitlab -n gitlab --timeout=1800s

GITLAB_PASSWORD="$(kubectl get secret gitlab-root -n gitlab -o jsonpath='{.data.password}' | base64 -d)"

port_forward "$GITLAB_PF_PID" gitlab gitlab "${GITLAB_PORT}:${GITLAB_PORT}"
until curl -sf "$GITLAB_URL/users/sign_in" >/dev/null; do
    sleep 5
done

# -----------------------------
# GitLab project with the app manifests
# -----------------------------

info "Creating public GitLab project root/$PROJECT_PATH"
kubectl exec -n gitlab deploy/gitlab -- gitlab-rails runner "
user = User.find_by_username('root')
unless Project.find_by_full_path('root/$PROJECT_PATH')
  project = Projects::CreateService.new(user,
    name: '$PROJECT_PATH', path: '$PROJECT_PATH',
    namespace_id: user.namespace.id,
    visibility_level: Gitlab::VisibilityLevel::PUBLIC).execute
  raise project.errors.full_messages.join(', ') unless project.persisted?
end
puts 'Project ready'
"

AUTH_HEADER="Authorization: Basic $(printf 'root:%s' "$GITLAB_PASSWORD" | base64 | tr -d '\n')"

# Seed only an empty project, so a re-run never undoes a v2 change
if [ -z "$(git ls-remote "$REPO_URL" main)" ]; then
    info "Pushing the app manifests (v1) to GitLab"
    TMP_REPO="$(mktemp -d)"
    mkdir "$TMP_REPO/confs"
    cp "$CONFS_DIR"/app/*.yaml "$TMP_REPO/confs/"
    git -C "$TMP_REPO" init -q -b main
    git -C "$TMP_REPO" add .
    git -C "$TMP_REPO" -c user.name="IoT bonus" -c user.email="iot@localhost" commit -q -m "playground v1"
    git -C "$TMP_REPO" -c http.extraHeader="$AUTH_HEADER" push -q "$REPO_URL" main
    rm -rf "$TMP_REPO"
else
    echo "Project already has a main branch, not overwriting it"
fi

# -----------------------------
# Argo CD application
# -----------------------------

info "Applying Argo CD application"
kubectl apply -f "$CONFS_DIR/application.yaml"

echo "Waiting for Argo CD to deploy the app in dev..."
until kubectl get deployment "$APP_NAME" -n dev >/dev/null 2>&1; do
    sleep 5
done
kubectl rollout status deployment/"$APP_NAME" -n dev --timeout=300s

port_forward "$ARGOCD_PF_PID" argocd argocd-server "${ARGOCD_PORT}:443"
ARGO_PASS="$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d)"

cat <<EOF

=====================================
 GitLab   $GITLAB_URL
=====================================
Username: root
Password: $GITLAB_PASSWORD
Project:  $GITLAB_URL/root/$PROJECT_PATH

=====================================
 Argo CD  https://localhost:$ARGOCD_PORT
=====================================
Username: admin
Password: $ARGO_PASS

=====================================
 App
=====================================
curl http://localhost:$APP_PORT/

Change version: edit confs/deployment.yaml (v1 -> v2) in the GitLab
project (web UI, or git clone $REPO_URL), then watch Argo CD sync.
EOF
