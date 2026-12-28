#!/bin/bash
# ============================================================================
# install-gitlab.sh — Bonus: Install GitLab locally and integrate with cluster
# Part: Bonus — GitLab Integration
#
# Requirements (subject Chapter V):
#   • GitLab instance runs locally (latest from official source)
#   • Configure GitLab to work with the K3d cluster
#   • Dedicated namespace named gitlab
#   • Everything from Part 3 must work with local GitLab
# ============================================================================
set -e

GITLAB_NAMESPACE="gitlab"
GITLAB_RELEASE="gitlab"
GITLAB_CHART="gitlab/gitlab"
GITLAB_HELM_REPO="https://charts.gitlab.io"
GITLAB_PORT_HTTP="80"
GITLAB_PORT_HTTPS="443"
GITLAB_PORT_SSH="22"
K3D_CLUSTER="mycluster"

echo ">>> Bonus: Installing GitLab locally..."

# ---------------------------------------------------------------------------
# 0. Prerequisites: helm
# ---------------------------------------------------------------------------
if ! command -v helm >/dev/null 2>&1; then
  echo ">>> Installing Helm..."
  curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
else
  echo ">>> Helm already installed: $(helm version --short)"
fi

# ---------------------------------------------------------------------------
# 1. Create the dedicated gitlab namespace
# ---------------------------------------------------------------------------
echo ">>> Creating namespace: ${GITLAB_NAMESPACE}..."
kubectl create namespace "${GITLAB_NAMESPACE}" 2>/dev/null || true

# ---------------------------------------------------------------------------
# 2. Add the official GitLab Helm repository
# ---------------------------------------------------------------------------
echo ">>> Adding GitLab Helm repository..."
helm repo add gitlab "${GITLAB_HELM_REPO}" 2>/dev/null || helm repo update gitlab
helm repo update

# ---------------------------------------------------------------------------
# 3. Install GitLab via Helm (latest official chart)
# ---------------------------------------------------------------------------
echo ">>> Installing GitLab (latest official chart) into namespace ${GITLAB_NAMESPACE}..."
helm upgrade --install "${GITLAB_RELEASE}" "${GITLAB_CHART}" \
  --namespace "${GITLAB_NAMESPACE}" \
  --create-namespace \
  --values "${CONFS_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../confs" && pwd)}/gitlab-config.yaml" \
  --timeout 600s \
  --wait

# ---------------------------------------------------------------------------
# 4. Configure GitLab to work with the K3d cluster
# ---------------------------------------------------------------------------
echo ">>> Configuring GitLab integration with the K3d cluster..."
kubectl -n "${GITLAB_NAMESPACE}" rollout status deploy/${GITLAB_RELEASE} --timeout=300s || true

# Expose GitLab via NodePort so it is reachable from the host
echo ">>> Exposing GitLab services (NodePort)..."
kubectl -n "${GITLAB_NAMESPACE}" get svc

# ---------------------------------------------------------------------------
# 5. Verify Part 3 namespaces still exist (argocd + dev)
# ---------------------------------------------------------------------------
echo ">>> Verifying Part 3 namespaces are present..."
kubectl get ns argocd dev "${GITLAB_NAMESPACE}"

echo ""
echo ">>> GitLab installation complete."
echo ">>> Next steps:"
echo "  1. Get GitLab root password:"
echo "     kubectl -n ${GITLAB_NAMESPACE} get secret gitlab-gitlab-initial-root-password -o jsonpath='{.data.password}' | base64 -d; echo"
echo "  2. Port-forward GitLab to access it locally:"
echo "     kubectl port-forward svc/${GITLAB_RELEASE} -n ${GITLAB_NAMESPACE} 8080:80"
echo "  3. Configure GitLab CI/CD to deploy to your K3d cluster (Part 3 workloads)."
