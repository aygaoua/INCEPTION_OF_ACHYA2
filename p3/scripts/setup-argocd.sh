#!/bin/bash
# ============================================================================
# setup-argocd.sh — Install Argo CD and configure continuous deployment
# Part 3: K3d and Argo CD
# ============================================================================
set -e

ARGOCD_NAMESPACE="argocd"
DEV_NAMESPACE="dev"

echo ">>> Creating namespaces..."
kubectl create namespace ${ARGOCD_NAMESPACE} 2>/dev/null || true
kubectl create namespace ${DEV_NAMESPACE} 2>/dev/null || true

echo ">>> Installing Argo CD..."
kubectl apply -n ${ARGOCD_NAMESPACE} -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

echo ">>> Waiting for Argo CD to be ready..."
kubectl wait --namespace ${ARGOCD_NAMESPACE} \
  --for=condition=ready pod \
  --selector=app.kubernetes.io/component=server \
  --timeout=180s 2>/dev/null || echo ">>> Argo CD still starting..."

echo ">>> Argo CD installed in namespace: ${ARGOCD_NAMESPACE}"
echo ">>> Dev namespace created: ${DEV_NAMESPACE}"
echo ""
echo ">>> Next steps:"
echo "  1. Port-forward Argo CD server: kubectl port-forward svc/argocd-server -n argocd 8080:443"
echo "  2. Get admin password: kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d"
echo "  3. Create Application resource pointing to your GitHub repo"
echo "  4. Deploy your app (v1) in the dev namespace"

kubectl get ns
kubectl get pods -n ${ARGOCD_NAMESPACE}
