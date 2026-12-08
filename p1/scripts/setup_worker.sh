#!/bin/bash
# ============================================================================
# setup_worker.sh — K3s Agent (Worker) on azgaouaSW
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

echo ">>> Retrieving K3s node token from synced folder..."
TOKEN=""
if [ -f /vagrant/node-token.txt ]; then
  TOKEN=$(cat /vagrant/node-token.txt)
elif [ -f /tmp/node-token.txt ]; then
  TOKEN=$(cat /tmp/node-token.txt)
fi

if [ -z "$TOKEN" ]; then
  echo "!!! ERROR: Could not find K3s node token."
  echo "!!! Make sure the server VM was provisioned first and the token file exists."
  exit 1
fi

echo ">>> Installing K3s in agent mode..."
curl -sfL https://get.k3s.io | sh -s - agent \
  --server https://192.168.56.110:6443 \
  --token "$TOKEN" \
  --node-ip 192.168.56.111

echo ">>> Installing kubectl (symlink to K3s bundled kubectl)..."
ln -sf /usr/local/bin/kubectl /usr/bin/kubectl

echo ">>> Waiting for K3s agent to join the cluster..."
for i in $(seq 1 30); do
  if kubectl get nodes >/dev/null 2>&1; then
    echo ">>> K3s agent has joined the cluster."
    break
  fi
  sleep 2
done

echo ">>> K3s agent setup complete."
kubectl get nodes
