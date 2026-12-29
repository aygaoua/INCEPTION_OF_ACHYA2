#!/bin/bash
# ============================================================================
# setup_k3s.sh — K3s Server for Part 2
# Three web applications with Ingress-based HOST routing
# ============================================================================
set -e

echo ">>> Installing prerequisites..."
apt-get update -y && apt-get install -y curl ca-certificates gnupg lsb-release

# Add swap to prevent K3s OOM on low-memory VMs
if [ ! -f /swapfile ]; then
  echo ">>> Adding 1 GB swapfile..."
  fallocate -l 1G /swapfile
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

echo ">>> Installing K3s in server mode..."
curl -sfL https://get.k3s.io | sh -s - server \
  --cluster-init \
  --tls-san 192.168.56.110 \
  --advertise-address 192.168.56.110 \
  --node-ip 192.168.56.110 \
  --write-kubeconfig-mode 644 \
  --disable=traefik

echo ">>> Waiting for K3s API server to be ready..."
for i in $(seq 1 60); do
  if kubectl cluster-info >/dev/null 2>&1; then
    echo ">>> K3s server is ready."
    break
  fi
  sleep 2
done
if ! kubectl cluster-info >/dev/null 2>&1; then
  echo "!!! ERROR: K3s API server did not become ready."
  exit 1
fi

echo ">>> Installing kubectl..."
ln -sf /usr/local/bin/kubectl /usr/bin/kubectl

# Install ingress controller (NGINX Ingress)
echo ">>> Installing NGINX Ingress Controller..."
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.8.2/deploy/static/provider/cloud/deploy.yaml 2>/dev/null || \
  kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/baremetal/deploy.yaml

echo ">>> Waiting for Ingress Controller to be ready..."
kubectl wait --namespace ingress-nginx \
  --for=condition=ready pod \
  --selector=app.kubernetes.io/component=controller \
  --timeout=120s 2>/dev/null || echo ">>> Ingress controller still starting, will be ready soon."

echo ">>> K3s server + Ingress setup complete."
kubectl get nodes
