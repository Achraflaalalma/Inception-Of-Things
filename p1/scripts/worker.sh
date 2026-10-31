#!/bin/bash
set -e

# vagrant-qemu does not configure the private NIC inside the guest
ip addr add 192.168.56.111/24 dev eth1 2>/dev/null || true
ip link set eth1 up
cat > /etc/systemd/system/private-nic.service <<UNIT
[Unit]
Before=network-online.target k3s.service k3s-agent.service
[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/bin/sh -c "ip addr add 192.168.56.111/24 dev eth1 || true; ip link set eth1 up"
[Install]
WantedBy=multi-user.target
UNIT
systemctl enable private-nic.service

apt-get update
apt-get install -y curl

until timeout 2 bash -c "cat < /dev/null > /dev/tcp/192.168.56.110/6443" 2>/dev/null; do
    sleep 2
done

TOKEN=iot-shared-token

curl -sfL https://get.k3s.io | \
K3S_URL="https://192.168.56.110:6443" \
K3S_TOKEN="$TOKEN" \
INSTALL_K3S_EXEC="agent --node-ip=192.168.56.111 --flannel-iface=eth1" \
sh -
