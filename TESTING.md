# Inception-of-Things: setup and defense checklist

Everything runs inside one Linux VM (the subject requires it).
On an Apple Silicon Mac (M3 or newer, macOS 15+) we use Lima:

```
Mac (ARM) ── Lima VM "iot": Debian 13, nested virtualization + Rosetta
             ├── p1 / p2: Vagrant + libvirt/KVM → Debian 13 VMs
             └── p3 / bonus: Docker + k3d
```

## 0. Host VM (once)

On the Mac, from the repo root:

```bash
brew install lima
limactl create --name iot --tty=false \
  --vm-type vz --nested-virt --rosetta \
  --cpus 4 --memory 8 --disk 50 \
  --mount-only "$PWD:w" --mount-type virtiofs \
  --set '.containerd.system = false | .containerd.user = false' \
  template:debian-13
limactl start iot
limactl shell iot          # every command below runs in here
```

- `--nested-virt`: lets the VM run the p1/p2 VMs (`/dev/kvm` must exist).
- `--rosetta`: runs Wil's app, which is published for Intel (amd64) only.
- On an Intel Linux PC, use any Debian/Ubuntu VM with nested VT-x/AMD-V on; Rosetta is not needed.

Inside the VM, from the repo root:

```bash
bash scripts/setup-host.sh   # Vagrant, libvirt/KVM, Debian 13 box
exit                         # log in again so the libvirt group applies
```

## Part 1: K3s and Vagrant

```bash
cd p1 && vagrant up
vagrant ssh alaalalmS -c "kubectl get nodes -o wide"
vagrant ssh alaalalmS -c "ip a"         # look for 192.168.56.110
vagrant ssh alaalalmSW -c "ip a"        # look for 192.168.56.111
```

Expected: 2 nodes `Ready`, `alaalalms` control-plane, `alaalalmsw` no role,
INTERNAL-IP 192.168.56.110 / .111. SSH works with no password.
The private interface is `enp3s0` here (not `eth1`): the scripts find it by IP.

Before Part 2: `vagrant destroy -f` (both parts use 192.168.56.110).

## Part 2: K3s and three apps

```bash
cd p2 && vagrant up             # deploys the apps and the Ingress itself
curl -H "Host: app1.com" 192.168.56.110     # app1
curl -H "Host: app2.com" 192.168.56.110     # app2
curl 192.168.56.110                         # app3 (default)
vagrant ssh alaalalmS -c "kubectl get all"  # app2 has 3/3 replicas
vagrant ssh alaalalmS -c "kubectl get ingress"
```

Then `vagrant destroy -f`.

## Part 3: K3d and Argo CD

```bash
bash p3/scripts/install.sh      # prints the Argo CD password
kubectl get ns                  # argocd, dev
kubectl get pods -n dev         # playground Running
curl http://localhost:8888/     # {"status":"ok", "message": "v1"}
```

Argo CD UI: https://localhost:8080 (`admin`, password printed by the script).
Lima forwards these ports, so the Mac browser works too.

Version switch, in https://github.com/Achraflaalalma/alaalalm-iot:

```bash
git clone https://github.com/Achraflaalalma/alaalalm-iot.git && cd alaalalm-iot
sed -i 's|playground:v1|playground:v2|' confs/deployment.yaml
git commit -am "v2" && git push
```

Click **Refresh** in Argo CD (otherwise it polls every 3 minutes), then
`curl http://localhost:8888/` shows `v2`. Push `v1` back afterwards.

If the Argo CD UI stops responding (port-forward ended):
`kubectl port-forward svc/argocd-server -n argocd 8080:443 &`

## Bonus: GitLab

Needs about 8 GB of RAM in the VM. Stop p3 first: `k3d cluster stop dev-cluster`.

```bash
bash bonus/scripts/install.sh   # 10-15 min the first time, prints both passwords
kubectl get ns                  # argocd, dev, gitlab
kubectl get pods -n gitlab
kubectl exec -n gitlab deploy/gitlab -- head -1 /opt/gitlab/version-manifest.txt
curl http://localhost:8889/     # v1
```

- GitLab: http://localhost:8081 (`root`, password printed by the script)
- Argo CD: https://localhost:8082
- Argo CD reads `http://gitlab.gitlab.svc.cluster.local:8081/root/alaalalm-iot.git`

Version switch: edit `confs/deployment.yaml` (v1 → v2) in the GitLab web UI, or
`git clone http://localhost:8081/root/alaalalm-iot.git`, change it, push as `root`.
Refresh in Argo CD, then `curl http://localhost:8889/` shows `v2`.

## Cleanup

```bash
bash scripts/clean.sh    # destroys p1/p2 VMs and the k3d clusters
```

On the Mac: `limactl stop iot` (keeps everything) or `limactl delete iot`.
