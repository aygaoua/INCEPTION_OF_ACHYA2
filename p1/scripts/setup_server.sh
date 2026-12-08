#!/bin/bash
# ============================================================================
# setup_server.sh — K3s Server (Controller) on azgaouaS
# Part 1: K3s and Vagrant
# ============================================================================
set -e

echo ">>> Updating package list..."
apt-get update -y

echo ">>> Installing prerequisites..."
apt-get install -y \
  curl \
  ca-certificates \
  gnupg \
  lsb-release

echo ">>> Installing K3s in server (controller) mode..."
# Install K3s server with:
#   - cluster-init for single-node or multi-node cluster
#   - tls-san for the server IP (needed for kubectl access)
#   - advertise-address and node-ip bound to the private network IP
curl -sfL https://get.k3s.io | sh -s - server \
  --cluster-init \
  --tls-san 192.168.56.110 \
  --advertise-address 192.168.56.110 \
  --node-ip 192.168.56.110 \
  --write-kubeconfig-mode 644

echo ">>> Waiting for K3s to be ready..."
for i in $(seq 1 30); do
  if kubectl get nodes >/dev/null 2>&1; then
    echo ">>> K3s server is ready."
    break
  fi
  sleep 2
done

echo ">>> Installing kubectl (symlink to K3s bundled kubectl)..."
ln -sf /usr/local/bin/kubectl /usr/bin/kubectl

echo ">>> Retrieving K3s node token..."
TOKEN=$(cat /var/lib/rancher/k3s/server/node-token)

echo ">>> Saving token to synced folder for worker to join..."
echo "$TOKEN" > /vagrant/node-token.txt 2>/dev/null || echo "$TOKEN" > /tmp/node-token.txt

echo ">>> K3s server setup complete."
echo ">>> Node token: $TOKEN"
echo ">>> Server IP: 192.168.56.110"

# Verify
kubectl get nodes
