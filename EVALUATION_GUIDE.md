# Inception of Things — Evaluation Guide

This guide explains the subject requirements, how this repository implements
them, what to demonstrate, and what the main Kubernetes resources do. The
official requirements are in [`en.subject.pdf`](./en.subject.pdf); the
repository's setup commands are in [`TESTING.md`](./TESTING.md).

## 1. Evaluation at a glance

The subject is a system-administration introduction to Kubernetes. Its mandatory
work must be completed in this order:

1. **Part 1 — K3s and Vagrant:** create a server VM and a worker VM; join both
   to one K3s cluster.
2. **Part 2 — K3s and three applications:** run three web applications on one
   K3s server and route requests by HTTP host using Ingress. App 2 must have
   three replicas.
3. **Part 3 — K3d and Argo CD:** create a K3d cluster, then have Argo CD deploy
   an application from a public GitHub repository and update it from v1 to v2
   after the repository changes.
4. **Bonus — GitLab:** repeat the Part 3 GitOps flow using a local GitLab
   instance. Bonus is evaluated only if every mandatory part works.

The evaluator runs the project on the evaluation computer. Keep the required
folders and files in the repository and be ready to run the commands and explain
the resources, not just show screenshots.

## 2. Subject checklist and this repository

| Requirement | Implementation / proof |
|---|---|
| Put the whole project in a VM; keep project folders at repository root | Run the project from the Debian host VM described in [`TESTING.md`](./TESTING.md). The root contains `p1/`, `p2/`, `p3/`, and `bonus/`. |
| Part 1: two Vagrant machines, 1 CPU and 512 MB or 1024 MB RAM recommended | [`p1/Vagrantfile`](./p1/Vagrantfile) defines two 1-CPU, 1024-MB VMs. |
| Part 1: server and worker hostnames, fixed IPs, passwordless SSH | The server is `alaalalmS` at `192.168.56.110`; the worker is `alaalalmSW` at `192.168.56.111`. Verify with `vagrant ssh` and `ip a`. |
| Part 1: K3s server/controller and K3s agent | [`p1/scripts/server.sh`](./p1/scripts/server.sh) installs K3s server mode; [`p1/scripts/worker.sh`](./p1/scripts/worker.sh) joins it as an agent. |
| Part 2: one server VM and three web apps | [`p2/Vagrantfile`](./p2/Vagrantfile), [`p2/confs/app1.yaml`](./p2/confs/app1.yaml), [`p2/confs/app2.yaml`](./p2/confs/app2.yaml), and [`p2/confs/app3.yaml`](./p2/confs/app3.yaml). |
| Part 2: route `app1.com` to app1, `app2.com` to app2, all other hosts to app3 | [`p2/confs/ingress.yaml`](./p2/confs/ingress.yaml); demonstrate with `curl` and the `Host` header. The subject specifically requires showing Ingress during the defense. |
| Part 2: app2 has three replicas | `spec.replicas: 3` in [`p2/confs/app2.yaml`](./p2/confs/app2.yaml); prove with `kubectl get deployment app2`. |
| Part 3: install Docker, K3d and needed tools from a script | [`p3/scripts/install.sh`](./p3/scripts/install.sh). |
| Part 3: Argo CD and `dev` namespaces; app deployed from public GitHub repository whose name includes a member login | [`p3/confs/application.yaml`](./p3/confs/application.yaml) points Argo CD at `Achraflaalalma/alaalalm-iot`, path `confs`, and destination namespace `dev`. Confirm the repository is public and that `alaalalm-iot` includes a group member's login for evaluation. |
| Part 3: two app versions and demonstrate Git-driven update | The app uses `wil42/playground` on port 8888. Change the image tag from `v1` to `v2` in the GitHub repo; show Argo CD sync and the changed response. |
| Bonus: local GitLab in `gitlab` namespace; Part 3 GitOps flow works with it | [`bonus/scripts/install.sh`](./bonus/scripts/install.sh) sets up the local cluster and repository; manifests are in [`bonus/confs/`](./bonus/confs). |
| Correct submission layout | The files listed in [Repository file inventory](#3-repository-file-inventory) are at the repository root or under their required project folders. |

## 3. Repository file inventory

This is the project file inventory, excluding Git internals and generated Vagrant
state. `EVALUATION_GUIDE.md` is this guide.

```text
.gitignore
TESTING.md
EVALUATION_GUIDE.md
en.subject.pdf
bonus/
  confs/
    app/
      deployment.yaml
      service.yaml
    application.yaml
    gitlab.yaml
  scripts/
    install.sh
p1/
  Vagrantfile
  confs/
    .gitkeep
  scripts/
    server.sh
    worker.sh
p2/
  Vagrantfile
  confs/
    app1.yaml
    app2.yaml
    app3.yaml
    ingress.yaml
  scripts/
    server.sh
p3/
  confs/
    application.yaml
  scripts/
    install.sh
scripts/
  clean.sh
  setup-host.sh
```

### What each area is for

- **`p1/`** — Vagrant configuration and provisioning scripts for the two-node
  K3s cluster. `p1/confs/.gitkeep` keeps the otherwise-empty directory in Git.
- **`p2/`** — Vagrant configuration, K3s provisioning, three app
  Deployments/Services, and the Ingress routing rules.
- **`p3/`** — K3d/Argo CD install script and the Argo CD `Application` manifest
  that tracks the public GitHub repository.
- **`bonus/`** — GitLab, Argo CD, and app manifests plus the script that starts
  the local-GitLab GitOps demonstration.
- **`scripts/setup-host.sh`** — prepares a Debian Linux host VM for p1/p2:
  Vagrant, libvirt, QEMU/KVM, and the Debian Vagrant box.
- **`scripts/clean.sh`** — removes generated p1/p2 VMs and p3/bonus K3d
  clusters, as well as project port-forwards and generated state. Read it
  before running: cleanup is intentionally destructive to those lab resources.
- **`TESTING.md`** — concise setup and test command checklist.
- **`en.subject.pdf`** — official project requirements.
- **`.gitignore`** — excludes generated `.vagrant/` state and `node_modules`.

## 4. Concepts to explain at the defense

### Virtualization and cluster tools

- **Vagrant** creates and controls reproducible virtual machines from a
  `Vagrantfile`. Here it uses the libvirt/KVM provider for p1 and p2.
- **libvirt/KVM/QEMU** provide the VM virtualization layer on the Linux host.
  The macOS setup in `TESTING.md` uses Lima to provide that Linux host.
- **K3s** is a lightweight Kubernetes distribution. In p1/p2 it is installed
  directly in the Debian VMs.
- **K3d** runs K3s cluster nodes inside Docker containers. In p3/bonus, Docker
  is the prerequisite and the cluster is created by K3d.
- **Vagrant is not Kubernetes:** Vagrant manages VMs; Kubernetes/K3s manages
  containers and workloads inside a cluster.
- **K3s vs K3d:** K3s is the Kubernetes distribution; K3d is a helper for
  running K3s clusters in Docker.

### Kubernetes building blocks

- **Cluster:** the control plane plus the nodes it manages.
- **Node:** a machine registered in the cluster. In p1, `alaalalms` is the
  control-plane/server node and `alaalalmsw` is the worker/agent.
- **Control plane/server:** exposes the Kubernetes API and coordinates
  scheduling and cluster state. A worker joins it using the server URL and a
  shared K3s token.
- **Worker/agent:** runs workloads assigned by the control plane. `<none>` in
  the `ROLES` column does not mean the node is broken; it means no special role
  label is displayed.
- **Pod:** the smallest schedulable Kubernetes unit; it contains one or more
  containers. A Deployment creates and replaces its Pods.
- **Deployment:** declares the desired number and template of Pods. Kubernetes
  works to keep the actual number at the declared replica count.
- **Replica:** one running copy of an app Pod. App 2's three replicas provide
  three copies; they are not three separate VMs.
- **Service:** gives a stable in-cluster address and port for a group of Pods,
  selected by labels. In p2, each Service forwards port 80 to the app container
  port 5678.
- **Ingress:** HTTP routing rules. In p2, the `Host` value selects app1 or app2;
  a rule without a host sends unmatched hosts to app3.
- **Ingress controller:** software that implements Ingress rules. K3s installs
  Traefik; an Ingress object is only the routing configuration, not the
  controller itself.
- **Namespace:** a logical grouping boundary for Kubernetes objects. Part 3
  uses `argocd` for Argo CD and `dev` for the application; bonus adds `gitlab`.
- **`kubectl`:** command-line client that sends requests to the Kubernetes API
  using the current kubeconfig/context.
- **Kubeconfig/context:** connection details and the selected cluster/user.
  K3d scripts merge the generated K3d config and switch to that cluster.
- **NodePort:** exposes a Service on a port on the K3d node. This project maps
  host port `8888` (or bonus `8889`) to node port `30888`.

### GitOps and the Part 3 update

- **Argo CD** watches the Git repository and compares its declared manifests
  with live cluster resources.
- The Argo CD **Application** says which repository, revision, and directory to
  watch, and where to deploy it.
- **Automated sync** applies repository changes without manually applying the
  app manifests. `prune: true` removes resources deleted from Git;
  `selfHeal: true` reverts live changes that drift from Git.
- Changing the image tag in Git is the desired-state change. Argo CD observes
  it, Kubernetes replaces the old Pods, and the new app version responds.
- The local GitLab bonus is the same idea with a self-hosted Git repository as
  Argo CD's source.

## 5. Before the evaluation

1. **Use a Linux VM as the project host.** The subject requires the project to
   run in a VM. On Apple Silicon macOS, follow the Lima steps in
   [`TESTING.md`](./TESTING.md), then run the remaining commands inside that
   Debian VM. `scripts/setup-host.sh` checks for `/dev/kvm`; it is not intended
   to run directly in macOS.
2. **Prepare p1/p2 host dependencies once** inside the Linux VM:

   ```bash
   bash scripts/setup-host.sh
   ```

   Log out and back in after it adds the user to the `libvirt` and `kvm` groups.
3. **Check the GitHub source for p3.** Argo CD needs access to the repository
   configured in `p3/confs/application.yaml`; ensure it is public and the
   versioned manifests are present.
4. **Keep secrets private.** The install scripts print generated initial
   passwords for the demo UIs. Do not commit passwords or paste them into the
   submission.
5. **Run p1, p2, p3 in order.** p1 and p2 reuse `192.168.56.110`; destroy p1
   before starting p2. For bonus, stop p3 first to free resources.

## 6. Part 1 — two-node K3s cluster with Vagrant

### Start and inspect

```bash
cd p1
vagrant up
vagrant status
vagrant ssh alaalalmS -c "kubectl get nodes -o wide"
vagrant ssh alaalalmS -c "ip a"
vagrant ssh alaalalmSW -c "ip a"
```

Expected:

- Two nodes are `Ready`.
- The server node is `alaalalms` with role `control-plane` and IP
  `192.168.56.110`.
- The worker is `alaalalmsw` with role `<none>` and IP `192.168.56.111`.
- Both report the same K3s version.
- SSH works without a password through Vagrant.

`kubectl get nodes` is run on the server, but it queries the cluster and lists
**all** registered nodes, including the worker. `-o wide` adds details such as
IP, operating system, and container runtime.

### How the p1 scripts work

1. The Vagrantfile defines the machine names, hostnames, static private IPs,
   CPU/RAM, provider, and provisioning scripts.
2. The server script finds which network interface owns `192.168.56.110`
   instead of assuming a name like `eth1`; it installs K3s in server mode.
3. The worker script waits until the server API is reachable at port 6443,
   then installs K3s in agent mode with the server URL and shared token.
4. K3s supplies the `kubectl` command on the machines.

### Clean up before p2

```bash
vagrant destroy -f
cd ..
```

Both p1 and p2 use the same server IP, so they should not be running
simultaneously.

## 7. Part 2 — three apps and Ingress

### Start and wait for readiness

```bash
cd p2
vagrant up
```

The p2 provisioning script applies the manifests and waits for Deployments to
become available. To explicitly verify app and Ingress-controller readiness
before testing HTTP routing, run:

```bash
vagrant ssh alaalalmS -c \
  'kubectl rollout status deployment/app1 --timeout=300s &&
   kubectl rollout status deployment/app2 --timeout=300s &&
   kubectl rollout status deployment/app3 --timeout=300s &&
   kubectl rollout status deployment/traefik -n kube-system --timeout=300s'
```

Then confirm app2 has three ready replicas and that Services have endpoints:

```bash
vagrant ssh alaalalmS -c "kubectl get deployments"
vagrant ssh alaalalmS -c "kubectl get endpoints app1 app2 app3"
```

The expected app2 Deployment is `3/3`. Its Service endpoints should include
three Pod IPs. The Traefik rollout check confirms the Ingress controller is
available; the app rollout checks confirm the backends are available.

### Demonstrate routing

```bash
curl -H "Host: app1.com" http://192.168.56.110/
curl -H "Host: app2.com" http://192.168.56.110/
curl http://192.168.56.110/
```

Expected response bodies: `app1`, `app2`, and `app3`, respectively. The
`Host` header is part of the HTTP request; it lets Ingress choose a rule even
though all requests connect to the same IP address.

Show the requested Ingress and supporting resources:

```bash
vagrant ssh alaalalmS -c "kubectl get ingress"
vagrant ssh alaalalmS -c "kubectl describe ingress apps-ingress"
vagrant ssh alaalalmS -c "kubectl get deployments,services,endpoints"
```

`kubectl get all` is useful, but it does not include every Kubernetes resource
type; use `kubectl get ingress` separately for the required Ingress
demonstration.

### Explain the manifests

- `app1.yaml`, `app2.yaml`, and `app3.yaml` each define a Deployment and a
  ClusterIP Service. The Deployment's label selector matches the Pod template
  labels; the Service selects those Pods.
- App containers listen on 5678; each Service exposes port 80 and forwards to
  target port 5678.
- `app2.yaml` requests three replicas; apps 1 and 3 request one each.
- `ingress.yaml` uses the `traefik` Ingress class. It maps `app1.com` to
  Service `app1`, `app2.com` to `app2`, and the hostless default rule to
  `app3`.

### Clean up

```bash
vagrant destroy -f
cd ..
```

## 8. Part 3 — K3d and Argo CD

Run inside the Linux host VM from the repository root:

```bash
bash p3/scripts/install.sh
```

The script installs/starts Docker, installs `kubectl` and K3d if missing,
creates or starts the `dev-cluster`, selects its kubeconfig context, creates
the `argocd` and `dev` namespaces, installs Argo CD, applies the Argo CD
Application, waits for the app Deployment, and starts an Argo CD port-forward.
It prints the initial admin password; use it for the UI, but do not save it in
the repository.

### Verify the cluster and app

```bash
kubectl config current-context
kubectl get nodes
kubectl get namespaces
kubectl get pods -n argocd
kubectl get pods -n dev
kubectl get applications.argoproj.io -n argocd
kubectl rollout status deployment/playground -n dev --timeout=300s
curl http://localhost:8888/
```

Expected: namespaces `argocd` and `dev`; the Argo CD components and the
`playground` Pod are ready; the application is Synced/Healthy; the response
shows v1, for example:

```json
{"status":"ok", "message": "v1"}
```

Open the Argo CD UI at `https://localhost:8080` with username `admin` and the
password printed by the script. The UI shows the Application, its Git source,
sync state, and deployed resources.

### Demonstrate the GitOps version change

1. In the configured public GitHub repo, change
   `confs/deployment.yaml` from `wil42/playground:v1` to
   `wil42/playground:v2`.
2. Commit and push the change.
3. Refresh the Application in Argo CD (or wait for its polling interval) and
   confirm it becomes Synced/Healthy with the v2 image.
4. Verify the running app:

   ```bash
   kubectl rollout status deployment/playground -n dev --timeout=300s
   curl http://localhost:8888/
   ```

   The response should now show `"message": "v2"`.
5. Restore v1 in Git and push it back if the evaluation setup is expected to
   start in the original state.

The essential proof is both sides of the change: the Git manifest has v2 and
the live application actually returns v2.

## 9. Bonus — local GitLab

The subject says bonus is optional and is assessed only after all mandatory
requirements pass. It requires the GitLab instance to run locally, use a
dedicated `gitlab` namespace, and support the same Part 3 GitOps flow.

Stop p3 first to free memory, then run:

```bash
k3d cluster stop dev-cluster
bash bonus/scripts/install.sh
```

The script creates or starts `bonus-cluster`, creates `argocd`, `dev`, and
`gitlab` namespaces, installs Argo CD and GitLab, creates a local GitLab
project, seeds the app manifests if the repo is empty, and configures Argo CD
to read from that GitLab project. The GitLab Deployment uses the official
`gitlab/gitlab-ce:latest` image. The first startup can take several minutes.
The script prints the initial GitLab and Argo CD credentials.

Verify:

```bash
kubectl config current-context
kubectl get namespaces
kubectl get pods -n gitlab
kubectl exec -n gitlab deploy/gitlab -- \
  head -1 /opt/gitlab/version-manifest.txt
kubectl get pods -n argocd
kubectl get pods -n dev
kubectl get applications.argoproj.io -n argocd
curl http://localhost:8889/
```

Useful URLs:

- GitLab: `http://localhost:8081` (`root` plus the password printed by the
  script).
- Argo CD: `https://localhost:8082` (`admin` plus the password printed by the
  script).
- App: `http://localhost:8889/`.

Change the image tag in the GitLab repository from v1 to v2, refresh the Argo
CD Application, and verify that the response changes to v2. The bonus
Application's repository URL is the in-cluster service
`gitlab.gitlab.svc.cluster.local:8081`, not the host's `localhost`.

## 10. Common evaluation questions

**Why does `kubectl get nodes` show the worker when run on the server?**

The command asks the cluster API for every registered node. Running it through
SSH on the server does not limit it to that VM.

**What does `Ready` mean?**

Kubernetes considers the node healthy and able to accept workloads. It does
not, by itself, prove every app or Ingress route is ready.

**What is the difference between a Service and an Ingress?**

A Service provides a stable endpoint for matching Pods inside the cluster.
Ingress adds HTTP host/path routing rules to select a Service. Traefik is the
controller that implements those rules.

**Why does app2 have three Pods?**

Its Deployment declares three replicas. The Deployment controller maintains
that desired count; the Service distributes requests among the matching Pods.

**Why use an HTTP `Host` header?**

All three domains resolve to the same VM IP for this exercise. Ingress uses the
request's host name to select the backend Service.

**What does Argo CD do after a Git push?**

It detects the changed desired state, applies the manifests, and reports sync
and health status. Kubernetes then replaces Pods to match the new image tag.

**What is the difference between `vagrant up` and the K3d install script?**

`vagrant up` provisions VMs for p1/p2. The p3 script creates a Kubernetes
cluster in Docker containers using K3d; it does not create Vagrant VMs.

**Why destroy p1 before p2?**

Both use `192.168.56.110`, so running both at once can cause an IP conflict.

**Why verify nodes, Deployments, Ingress, and the HTTP response separately?**

They prove different layers: cluster membership, workload readiness, routing
configuration/controller, and end-to-end application behavior.

## 11. Troubleshooting and cleanup

- **`/dev/kvm` missing:** run `scripts/setup-host.sh` inside the Linux VM with
  nested virtualization enabled, not directly on macOS.
- **`vagrant up` cannot reach an IP or provision a node:** inspect
  `vagrant status`, `vagrant ssh ... -c "ip a"`, and the provisioning output.
  The scripts locate the interface by IP because its name can vary.
- **p2 curl returns the wrong app:** check Ingress rules, the Traefik rollout,
  Services, and endpoints; ensure the Host header is exactly `app1.com` or
  `app2.com`.
- **App2 has fewer than three ready replicas:** inspect
  `kubectl describe deployment app2` and `kubectl get pods`; wait for the
  rollout or investigate image/pod events.
- **p3 app does not update:** check the Git push and image tag, Argo CD
  repository/path/revision, Application sync/health state, and rollout in
  namespace `dev`.
- **`kubectl` shows the wrong cluster:** check `kubectl config current-context`.
  The p3 and bonus scripts select different K3d contexts.
- **Argo CD UI stops responding:** its port-forward may have stopped. The
  recovery command is documented in [`TESTING.md`](./TESTING.md).
- **GitLab takes a long time:** its first boot is resource-intensive. Check
  `kubectl get pods -n gitlab` and `kubectl describe pod` before retrying.

To destroy lab resources when finished, run from the repository root:

```bash
bash scripts/clean.sh
```

This removes p1/p2 Vagrant state and both named K3d clusters, and stops project
port-forwards. To stop the outer Lima VM without deleting it, use
`limactl stop iot` on macOS; deleting it removes the VM and its contents.
