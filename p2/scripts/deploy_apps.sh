#!/bin/bash
# ============================================================================
# deploy_apps.sh — Deploy 3 web applications with Ingress routing
# Part 2: K3s and Three Simple Applications
# ============================================================================
set -e

CONFS_DIR="/vagrant/confs"

echo ">>> Deploying App 1..."
kubectl apply -f ${CONFS_DIR}/app1-deployment.yaml

echo ">>> Deploying App 2 (3 replicas)..."
kubectl apply -f ${CONFS_DIR}/app2-deployment.yaml

echo ">>> Deploying App 3 (default)..."
kubectl apply -f ${CONFS_DIR}/app3-deployment.yaml

echo ">>> Deploying Ingress..."
kubectl apply -f ${CONFS_DIR}/ingress.yaml

echo ">>> Waiting for deployments to be ready..."
kubectl rollout status deployment/app1-deployment --timeout=60s
kubectl rollout status deployment/app2-deployment --timeout=60s
kubectl rollout status deployment/app3-deployment --timeout=60s

echo ">>> All applications deployed."
echo ""
echo ">>> Test with:"
echo "  curl -H 'Host: app1.com' http://192.168.56.110/"
echo "  curl -H 'Host: app2.com' http://192.168.56.110/"
echo "  curl http://192.168.56.110/            # default → app3"

kubectl get pods -o wide
kubectl get svc
kubectl get ingress
