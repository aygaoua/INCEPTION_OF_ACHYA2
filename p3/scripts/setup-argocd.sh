#!/bin/bash
# ============================================================================
# setup-argocd.sh — Install Argo CD and configure continuous deployment
# Part 3: K3d and Argo CD
# ============================================================================
set -e

ARGOCD_NAMESPACE="argocd"
DEV_NAMESPACE="dev"
CONFS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../confs" && pwd)"

echo ">>> Creating namespaces..."
kubectl create namespace ${ARGOCD_NAMESPACE} 2>/dev/null || true
kubectl create namespace ${DEV_NAMESPACE} 2>/dev/null || true

echo ">>> Applying dev namespace and application manifests..."
kubectl apply -f ${CONFS_DIR}/namespace-dev.yaml
kubectl apply -f ${CONFS_DIR}/deployment.yaml

echo ">>> Installing Argo CD..."
kubectl apply -n ${ARGOCD_NAMESPACE} -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

echo ">>> Waiting for Argo CD to be ready..."
kubectl wait --namespace ${ARGOCD_NAMESPACE} \
  --for=condition=ready pod \
  --selector=app.kubernetes.io/component=server \
  --timeout=180s 2>/dev/null || echo ">>> Argo CD still starting..."

echo ">>> Applying Argo CD Application (points to your GitHub repo)..."
kubectl apply -f ${CONFS_DIR}/argocd-app.yaml

echo ">>> Argo CD installed in namespace: ${ARGOCD_NAMESPACE}"
echo ">>> Dev namespace created: ${DEV_NAMESPACE}"
echo ""
echo ">>> Next steps:"
echo "  1. Edit p3/confs/argocd-app.yaml and set repoURL to YOUR public GitHub repo"
echo "  2. Port-forward Argo CD server: kubectl port-forward svc/argocd-server -n argocd 8080:443"
echo "  3. Get admin password: kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d"
echo "  4. Switch app version: sed -i 's/wil42\\/playground\\:v1/wil42\\/playground\\:v2/g' p3/confs/deployment.yaml && git push"

kubectl get ns
kubectl get pods -n ${ARGOCD_NAMESPACE}
kubectl get pods -n ${DEV_NAMESPACE}
