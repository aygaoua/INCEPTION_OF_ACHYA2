#!/bin/bash
# ============================================================================
# install-packages.sh — Install Docker, K3d, kubectl, and dependencies
# Part 3: K3d and Argo CD
# Run this on your VM (not via Vagrant — Part 3 is done directly on the VM)
# ============================================================================
set -e

echo ">>> Updating package list..."
apt-get update -y

echo ">>> Installing prerequisites..."
apt-get install -y \
  curl \
  ca-certificates \
  gnupg \
  lsb-release \
  apt-transport-https \
  software-properties-common

echo ">>> Installing Docker..."
# Add Docker's official GPG key
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg

# Add Docker repository
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
  tee /etc/apt/sources.list.d/docker.list > /dev/null

apt-get update -y
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Add current user to docker group (run this script as sudo, then adjust user)
usermod -aG docker vagrant 2>/dev/null || usermod -aG docker $(whoami) 2>/dev/null || true

echo ">>> Installing kubectl..."
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl

echo ">>> Installing K3d..."
curl -s https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | bash

echo ">>> All packages installed."
echo ">>> Docker version:"
docker --version
echo ">>> K3d version:"
k3d version
echo ">>> kubectl version:"
kubectl version --client
