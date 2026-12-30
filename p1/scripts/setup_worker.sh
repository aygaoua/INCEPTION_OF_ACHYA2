#!/bin/bash
set -euo pipefail

firewall-cmd --permanent --zone=trusted --add-source=10.42.0.0/16
firewall-cmd --permanent --zone=trusted --add-source=10.43.0.0/16
firewall-cmd --permanent --zone=trusted --add-source=192.168.56.110/32
firewall-cmd --reload
install -D -m 600 /home/vagrant/.agent-token /etc/rancher/k3s/agent-token
rm -f /home/vagrant/.agent-token

# On Rocky the systemd notify handshake can stall after the node joins.
# Start with Type=exec and check Kubernetes readiness directly below.
curl -fsSL --connect-timeout 10 --retry 3 https://get.k3s.io | INSTALL_K3S_TYPE=exec sh -s - agent \
  --server https://192.168.56.110:6443 \
  --token-file /etc/rancher/k3s/agent-token \
  --node-ip 192.168.56.111 --flannel-iface enp0s8

ln -sfn /usr/local/bin/kubectl /usr/bin/kubectl
export KUBECONFIG=/var/lib/rancher/k3s/agent/kubelet.kubeconfig
for attempt in {1..90}; do
  if [[ -s "$KUBECONFIG" ]] && curl -fsS --max-time 2 http://127.0.0.1:10248/healthz >/dev/null 2>&1 &&
     [[ $(kubectl --request-timeout=5s get node azgaouasw -o 'jsonpath={.status.conditions[?(@.type=="Ready")].status}' 2>/dev/null) == True ]]; then
    systemctl is-active k3s-agent
    kubectl get node azgaouasw -o wide
    exit 0
  fi
  sleep 2
done
echo "K3s worker failed to become Ready. Check journalctl -u k3s-agent." >&2
exit 1
