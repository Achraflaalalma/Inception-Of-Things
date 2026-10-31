#!/bin/bash
set -e

# vagrant-qemu does not configure the private NIC inside the guest
ip addr add 192.168.56.110/24 dev eth1 2>/dev/null || true
ip link set eth1 up
cat > /etc/systemd/system/private-nic.service <<UNIT
[Unit]
Before=network-online.target k3s.service k3s-agent.service
[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/bin/sh -c "ip addr add 192.168.56.110/24 dev eth1 || true; ip link set eth1 up"
[Install]
WantedBy=multi-user.target
UNIT
systemctl enable private-nic.service

apt-get update
apt-get install -y curl

curl -sfL https://get.k3s.io | \
INSTALL_K3S_EXEC="server \
  --node-ip=192.168.56.110 \
  --flannel-iface=eth1 \
  --advertise-address=192.168.56.110 \
  --tls-san=192.168.56.110 \
  --token=iot-shared-token \
  --write-kubeconfig-mode=644" \
sh -


until kubectl get node >/dev/null 2>&1; do
    sleep 2
done


echo "K3s server is ready"
