#!/bin/bash
set -euo pipefail

# Keep the single-CPU VM usable during image pulls and K3s startup.
if [[ ! -f /swapfile ]]; then
  install -m 600 /dev/null /swapfile
  fallocate -l 1G /swapfile
  mkswap /swapfile
fi
swapon --show=NAME --noheadings | grep -qx /swapfile || swapon /swapfile
grep -q '^/swapfile ' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab

# K3s pod and service networks on Rocky Linux.
firewall-cmd --permanent --zone=trusted --add-source=10.42.0.0/16
firewall-cmd --permanent --zone=trusted --add-source=10.43.0.0/16
firewall-cmd --permanent --zone=trusted --add-source=192.168.56.111/32
firewall-cmd --reload
install -D -m 600 /home/vagrant/.agent-token /etc/rancher/k3s/agent-token
rm -f /home/vagrant/.agent-token

# A single server uses K3s's default SQLite datastore.
curl -fsSL --connect-timeout 10 --retry 3 https://get.k3s.io | sh -s - server \
  --node-ip 192.168.56.110 --advertise-address 192.168.56.110 \
  --tls-san 192.168.56.110 --flannel-iface enp0s8 \
  --disable metrics-server --disable local-storage \
  --disable traefik --disable servicelb \
  --agent-token-file /etc/rancher/k3s/agent-token

# Rocky sudo uses a secure PATH that excludes /usr/local/bin.
ln -sfn /usr/local/bin/kubectl /usr/bin/kubectl

# The API can return an empty node list during bootstrap.
kubectl wait --for=create node/azgaouas --timeout=180s
kubectl wait --for=condition=Ready node/azgaouas --timeout=180s
kubectl get --raw=/readyz
echo
kubectl get nodes -o wide
