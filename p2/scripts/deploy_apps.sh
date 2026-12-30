#!/bin/bash
set -euo pipefail

kubectl apply -f /home/vagrant/confs
for app in app1 app2 app3; do
  kubectl rollout status "deployment/$app-deployment" --timeout=180s
done

# Verify real routing, including the rule with no host.
for host in app1.com app2.com unknown.example 192.168.56.110; do
  case "$host" in
    app1.com) expected="App 1" ;;
    app2.com) expected="App 2" ;;
    *)        expected="App 3" ;;
  esac
  for attempt in {1..30}; do
    if curl -fsS --max-time 5 -H "Host: $host" http://192.168.56.110/ | grep -q "$expected"; then
      echo "$host -> $expected"
      break
    fi
    if [[ "$attempt" == 30 ]]; then
      echo "Ingress failed for $host (expected $expected)" >&2
      exit 1
    fi
    sleep 2
  done
done
kubectl get deployments,services,ingress
