#!/bin/bash
# ============================================================================
# setup-k3d.sh — Create K3d cluster
# Part 3: K3d and Argo CD
# ============================================================================
set -e

CLUSTER_NAME="mycluster"

echo ">>> Creating K3d cluster: ${CLUSTER_NAME}..."
k3d cluster create ${CLUSTER_NAME} \
  --agents 1 \
  --port "80:80@loadbalancer" \
  --port "443:443@loadbalancer" \
  --port "8888:8888@loadbalancer"

echo ">>> Waiting for cluster to be ready..."
kubectl wait --for=condition=ready nodes --all --timeout=120s

echo ">>> K3d cluster created and ready."
kubectl cluster-info
kubectl get nodes
