#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
[[ $(kubectl config current-context) == k3d-mycluster ]] || {
  echo "Select k3d-mycluster before installing the bonus." >&2
  exit 1
}
kubectl get namespaces argocd dev
kubectl -n argocd get application playground-app
kubectl apply -f ../confs/gitlab-config.yaml
kubectl -n gitlab rollout status deployment/gitlab --timeout=20m
python3 gitops.py gitlab
echo 'GitLab UI: kubectl -n gitlab port-forward svc/gitlab 8929:80'
