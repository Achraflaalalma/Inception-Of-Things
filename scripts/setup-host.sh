#!/bin/bash
# Prepares the host VM (Debian 13) to run p1/p2: Vagrant + libvirt/KVM.
# p3 and bonus install their own tools (Docker, kubectl, k3d, Helm).
set -euo pipefail

if [ ! -c /dev/kvm ]; then
    echo "Error: /dev/kvm not found. Enable nested virtualization on this VM." >&2
    exit 1
fi

case "$(dpkg --print-architecture)" in
    arm64) QEMU_PKG="qemu-system-arm" ;;
    amd64) QEMU_PKG="qemu-system-x86" ;;
    *) echo "Error: unsupported architecture" >&2; exit 1 ;;
esac

echo "=> Installing Vagrant, libvirt and QEMU/KVM"
sudo apt-get update
sudo apt-get install -y \
    vagrant vagrant-libvirt \
    libvirt-daemon-system libvirt-clients \
    "$QEMU_PKG" qemu-utils qemu-efi-aarch64 \
    dnsmasq-base rsync curl git ca-certificates

echo "=> Enabling libvirt"
sudo systemctl enable --now libvirtd

echo "=> Giving $USER access to libvirt and KVM"
sudo usermod -aG libvirt,kvm "$USER"

# Debian's Vagrant (2.3) can't pick a box architecture, so add the right one
# by hand under the name the p1/p2 Vagrantfiles use.
BOX_URL="https://vagrantcloud.com/cloud-image/boxes/debian-13/versions/20260914.2601.0/providers/libvirt/$(dpkg --print-architecture)/vagrant.box"
if ! vagrant box list | grep -q "^debian-13 "; then
    echo "=> Adding Vagrant box debian-13 ($(dpkg --print-architecture))"
    curl -fL -o /tmp/debian-13.box "$BOX_URL"
    vagrant box add --name debian-13 /tmp/debian-13.box
    rm -f /tmp/debian-13.box
fi

echo "=> Checks"
vagrant --version
vagrant plugin list
sudo virsh -c qemu:///system list --all >/dev/null && echo "libvirt OK"

echo ""
echo "Done. Log out and back in (or run 'newgrp libvirt') so the group change applies."
