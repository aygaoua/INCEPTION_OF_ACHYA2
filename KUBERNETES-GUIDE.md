# Kubernetes Complete Reference Guide
**Project:** Inception-of-Things (IoT)
**Context:** System Administration introduction to Kubernetes using **K3s, K3d, Vagrant, and Argo CD**
**Author:** azgaoua
**Date:** 2026-12-15

This document covers everything you need to know about Kubernetes — what happens behind the scenes, the architecture, and how to write config files (manifests) and scripts — with concrete examples tied to this project's conventions (VMs, IPs, hostnames, image names).

---

## Table of Contents

1. [What is Kubernetes?](#what-is-kubernetes)
2. [Kubernetes Architecture — Behind the Scenes](#kubernetes-architecture)
3. [Core Kubernetes Objects](#core-kubernetes-objects)
4. [The Control Plane vs. Worker Nodes](#control-plane-vs-worker-nodes)
5. [Networking in Kubernetes](#networking-in-kubernetes)
6. [Services and Ingress](#services-and-ingress)
7. [ConfigMaps and Secrets](#configmaps-and-secrets)
8. [K3s — Lightweight Kubernetes](#k3s-lightweight-kubernetes)
9. [K3d — Kubernetes in Docker](#k3d-kubernetes-in-docker)
10. [Vagrant for VM Provisioning](#vagrant-for-vm-provisioning)
11. [Argo CD — GitOps Continuous Deployment](#argo-cd-gitops-continuous-deployment)
12. [Writing Kubernetes Manifests (YAML)](#writing-kubernetes-manifests-yaml)
13. [Writing Provisioning/Deploy Scripts](#writing-provisioningdeploy-scripts)
14. [Project File Conventions (this repo)](#project-file-conventions)
15. [kubectl Cheat Sheet](#kubectl-cheat-sheet)
16. [Troubleshooting & Debugging](#troubleshooting--debugging)
17. [Best Practices](#best-practices)

---

## 1. What is Kubernetes?

**Kubernetes (K8s)** is an open-source platform for automating deployment, scaling, and management of containerized applications. It groups containers that make up an application into logical units for easy management and discovery.

### Why Kubernetes?
| Problem without K8s | K8s Solution |
|---|---|
| App crashes at 3 AM | Auto-restart failed containers |
| Traffic spike | Horizontal scaling (add replicas) |
| Manual deployments | Declarative desired state |
| Host hardware waste | Bin-packing containers onto nodes |
| No health checks | Liveness/readiness probes |
| Vendor lock-in | Cloud-agnostic orchestration |

### Key Concepts
- **Declarative configuration:** You declare the *desired state* in YAML; Kubernetes makes reality match it.
- **Reconciliation loop:** The controller constantly compares actual state vs. desired state and acts on differences.
- **Immutable infrastructure:** You don't SSH into containers to fix them; you replace them with new versions.
- **Self-healing:** Failed containers are restarted, rescheduled, or replaced automatically.

---

## 2. Kubernetes Architecture — Behind the Scenes

A Kubernetes cluster is a set of machines (nodes) that run containerized workloads. Every cluster has at least one **control plane node** and one or more **worker nodes**.

### High-Level Diagram (logical)

```
                    CONTROL PLANE (master)
   +---------------------------------------------------------------++
   |  kube-apiserver   etcd   kube-scheduler   kube-controller-mgr  |
   |  (REST API)  (state)  (placement)  (node/pod controllers)     |
   +---------------------------------------------------------------++
                          |
                          | kubelet talks to API server
                          v
   +---------------------------------------------------------------++
   |  WORKER NODE 1                         WORKER NODE 2          |
   |  +-----+  +-----+                   +-----+  +-----+          |
   |  | Pod |  | Pod |                   | Pod |  | Pod |          |
   |  |kube-proxy|                 kube-proxy          |          |
   |  | kubelet |                   | kubelet |        |          |
   |  | container runtime |         | container runtime |         |
   +---------------------------------------------------------------++

### Control Plane Components

| Component | Role | Where it runs |
|---|---|---|
| **kube-apiserver** | Frontend of the control plane. All REST operations (kubectl, kubelet, controllers) talk to it. Validates and configures data for API objects. | Control plane node |
| **etcd** | Consistent, highly-available key-value store used as Kubernetes' backing store for all cluster data (state). | Control plane node |
| **kube-scheduler** | Watches for newly created Pods with no node assigned, and selects the best node for them. | Control plane node |
| **kube-controller-manager** | Runs controller routines: Node controller, Replication controller, Endpoints controller, ServiceAccount & Token controllers. | Control plane node |
| **cloud-controller-manager** | (Optional) Links cluster to cloud provider APIs. | Control plane node |

### Worker Node Components

| Component | Role |
|---|---|
| **kubelet** | Agent running on each node. Ensures containers in PodSpecs are running and healthy. Talks to the API server. |
| **kube-proxy** | Network proxy that implements Service VIPs and maintains network rules on the node. |
| **Container runtime** | Software responsible for running containers (e.g., containerd, CRI-O, Docker). K3s uses containerd by default. |
| **Pod** | Smallest deployable unit: one or more containers sharing storage/network, running on a node. |

### How a Request Flows (behind the scenes)

1. You run `kubectl apply -f deployment.yaml`.
2. `kubectl` sends the YAML to **kube-apiserver** via REST API.
3. The API server validates the object and writes the desired state into **etcd**.
4. **kube-scheduler** notices a new Pod with no node, picks a suitable worker node, and updates etcd (node assignment).
5. The **kubelet** on that node watches the API server, sees the Pod assigned to it, and tells the **container runtime** to pull and run the image.
6. **kube-proxy** sets up network rules so the Service can reach the Pod.
7. If a container dies, the **kubelet** restarts it; if the node dies, the **Node controller** reschedules the Pod elsewhere.

### The Reconciliation Loop

Kubernetes is a **control loop**:

```
Desired State (YAML/etcd)  ──►  Controller observes  ──►  Actual State
     ▲                                         │
     └─────────── reconcile differences ◄──────┘
```

If actual state != desired state, the controller takes action until they match.

---

## 3. Core Kubernetes Objects

Everything in K8s is an **object**. Objects are declared in YAML with these required fields:

| Field | Description | Example |
|---|---|---|
| `apiVersion` | API version (group/version) | `apps/v1`, `v1`, `networking.k8s.io/v1` |
| `kind` | Type of object | `Deployment`, `Service`, `Pod`, `Namespace` |
| `metadata` | Name, namespace, labels, annotations | `name: app1`, `namespace: dev` |
| `spec` | Desired state of the object | replicas, image, ports, etc. |
| `status` (optional) | Current state, filled by K8s | ready replicas, conditions |

### The most important objects you'll use:

1. **Pod** — one or more containers, shared network/storage.
2. **Deployment** — manages ReplicaSets and Pods; declarative updates/rollouts.
3. **Service** — stable IP/DNS + load balancer for a set of Pods (ClusterIP, NodePort, LoadBalancer).
4. **Ingress** — HTTP/L7 routing (host- and path-based) to Services.
5. **ConfigMap** — non-sensitive configuration data.
6. **Secret** — sensitive data (base64-encoded, not encrypted by default).
7. **Namespace** — virtual cluster for resource organization/quota/RBAC scope.
8. **Volume / PersistentVolumeClaim** — storage for Pods.

---

## 4. Control Plane vs. Worker Nodes (Project Context)

In this project:

| VM | Hostname | IP | Role | K3s Mode |
|---|---|---|---|---|
| VM 1 | `azgaouaS` | `192.168.56.110` | Control plane + worker | `server` (controller) |
| VM 2 | `azgaouaSW` | `192.168.56.111` | Worker only | `agent` |

The control plane (API server, scheduler, etcd) runs on `azgaouaS`. Worker `azgaouaSW` runs `kubelet` + `kube-proxy` + container runtime and executes workloads.

Part 1 builds this with **Vagrant + K3s**. Part 2 runs workloads on a single K3s server. Part 3 replaces Vagrant VMs with **K3d** (Docker-based nodes) and adds **Argo CD** for GitOps.

---

## 5. Networking in Kubernetes

### Four networking rules K8s requires:
1. All Pods can communicate with all other Pods (no NAT).
2. All nodes can communicate with all Pods (no NAT).
3. The IP a Pod sees itself as is the same IP others see.
4. Containers in a Pod share the same network namespace (same IP, localhost).

### Networking in this project:
- Private host-only network: `192.168.56.0/24`
- VMs communicate over this interface
- Pods get internal cluster IPs (e.g., `10.42.x.x` in K3s)
- Ingress exposes Services externally via host headers (`app1.com`, `app2.com`)

### CNI (Container Network Interface)
Kubernetes doesn't implement networking itself; it uses a CNI plugin. K3s uses **Flannel** by default. K3d uses its own CNI. The CNI assigns Pod IPs and sets up routing.

---

## 6. Services and Ingress

### Service types

| Type | Accessible From | Use Case |
|---|---|---|
| `ClusterIP` | Inside cluster only | Default; internal Pod-to-Pod communication |
| `NodePort` | Node IP:Port | Exposes service on each node's IP at a static port |
| `LoadBalancer` | External cloud LB | Cloud-provider load balancer |
| `ExternalName` | DNS CNAME | Maps service to external DNS name |

### Service example
```yaml
apiVersion: v1
kind: Service
metadata:
  name: app1-service
  labels:
    app: app1
  spec:
    type: ClusterIP
    selector:
      app: app1
    ports:
    - port: 80
      targetPort: 80    # port the container listens on
```
The `selector` matches Pod labels. K8s automatically creates Endpoints (IPs of matching Pods) and load-balances across them.

### Ingress
Ingress is an L7 (HTTP) router. It needs an **Ingress Controller** (e.g., nginx-ingress, Traefik — Traefik is built into K3s).

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: apps-ingress
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
spec:
  ingressClassName: nginx
  rules:
  - host: app1.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: app1-service
            port:
              number: 80
  - host: app2.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: app2-service
            port:
              number: 80
  - host: "*"
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: app3-service
            port:
              number: 80
```

**Testing:**
```bash
curl -H "Host: app1.com" http://192.168.56.110/
curl -H "Host: app2.com" http://192.168.56.110/
curl http://192.168.56.110/            # default → app3
```

---

## 7. ConfigMaps and Secrets

### ConfigMap (non-sensitive config)
```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: app1-config
  labels:
    app: app1
data:
  index.html: |
    <html><body><h1>Hello from App 1</h1></body></html>
```

### Secret (sensitive data, base64 only)
```yaml
apiVersion: v1
kind: Secret
metadata:
  name: db-credentials
type: Opaque
stringData:
  username: admin
  password: s3cr3t
```
Use in a Pod:
```yaml
env:
  - name: DB_USER
    valueFrom:
      secretKeyRef:
        name: db-credentials
        key: username
  - name: DB_PASS
    valueFrom:
      secretKeyRef:
        name: db-credentials
        key: password
```
Or mount as volumes (ConfigMap or Secret).

---

## 8. K3s — Lightweight Kubernetes

**K3s** is a certified Kubernetes distribution by Rancher, optimized for edge, IoT, CI/CD, and resource-constrained environments. It removes legacy/cloud providers, bundles everything in a single binary, uses `sqlite` by default (optional etcd), and runs containerd.

### Why K3s for this project?
- Small footprint (fits in 512 MB RAM VMs)
- Single-command install
- Built-in Traefik ingress controller
- Easy multi-node with a token

### Install K3s server (controller)
```bash
curl -sfL https://get.k3s.io | sh -s - server \
  --cluster-init \
  --tls-san 192.168.56.110 \
  --advertise-address 192.168.56.110 \
  --node-ip 192.168.56.110 \
  --write-kubeconfig-mode 644
```

| Flag | Purpose |
|---|---|
| `--cluster-init` | Initializes a new cluster (single or multi-node) |
| `--tls-san <IP>` | Adds IP to server TLS cert SANs so kubectl can connect via that IP |
| `--advertise-address <IP>` | IP the API server advertises to the cluster |
| `--node-ip <IP>` | IP of this node |
| `--write-kubeconfig-mode 644` | Makes `/etc/rancher/k3s/k3s.yaml` readable by non-root |

### Install K3s agent (worker)
```bash
curl -sfL https://get.k3s.io | sh -s - agent \
  --server https://192.168.56.110:6443 \
  --token <NODE_TOKEN> \
  --node-ip 192.168.56.111
```
- The token is at `/var/lib/rancher/k3s/server/node-token` on the server.
- Port 6443 is the K3s API server port.

### Accessing the cluster
```bash
# On the server VM
kubectl get nodes
kubectl get pods -A

# From your host (copy kubeconfig)
scp vagrant@192.168.56.110:/etc/rancher/k3s/k3s.yaml ~/.kube/config
sed -i 's/127.0.0.1/192.168.56.110/' ~/.kube/config
kubectl get nodes
```

### Check Traefik (K3s built-in ingress)
```bash
kubectl get pods -n kube-system | grep traefik
kubectl get service traefik -n kube-system
```

---

## 9. K3d — Kubernetes in Docker

**K3d** is a wrapper that runs K3s inside Docker containers. It's ideal for local development and CI because it's fast (no VMs) and disposable.

### Part 3 workflow (from the project)
1. Install Docker + K3d on a VM (script: `p3/scripts/install-packages.sh`)
2. Create a K3d cluster (script: `p3/scripts/setup-k3d.sh`)
3. Install Argo CD in `argocd` namespace (script: `p3/scripts/setup-argocd.sh`)
4. Create `dev` namespace and deploy app via Argo CD

### Example k3d commands
```bash
k3d cluster create mycluster --agents 2
k3d cluster list
k3d cluster delete mycluster
kubectl config use-context k3d-mycluster

# Create cluster with port mappings for ingress
k3d cluster create mycluster \
  -p "80:80@loadbalancer" \
  -p "443:443@loadbalancer" \
  --agents 2
```

### K3d vs K3s vs K3d
| | K3s | K3d |
|---|---|---|
| Runs on | Bare metal / VMs | Docker containers |
| Use case | Production-ish, edge, VMs | Local dev, CI, demos |
| Setup | Install binary per node | `k3d cluster create` |
| Speed | Slower (VM provisioning) | Fast (container startup) |

---

## 10. Vagrant for VM Provisioning

**Vagrant** manages virtual machines (VirtualBox, libvirt, etc.) declaratively. In Part 1 and Part 2 it provisions the Ubuntu VMs that run K3s.

### Vagrantfile anatomy (project conventions)
```ruby
VAGRANTFILE_API_VERSION = "2"

VM_BOX       = "ubuntu/jammy64"
VM_BOX_URL   = "https://cloud-images.ubuntu.com/releases/22.04/release/ubuntu-22.04-server-cloudimg-amd64-vagrant.box"
VM_CPUS      = 1
VM_MEMORY    = 512
NETWORK_IP_S = "192.168.56.110"
NETWORK_NAME = "private_network"

Vagrant.configure(VAGRANTFILE_API_VERSION) do |config|
  config.vm.define "azgaouaS" do |control|
    control.vm.box = VM_BOX
    control.vm.box_url = VM_BOX_URL
    control.vm.hostname = "azgaouaS"
    control.vm.network NETWORK_NAME, ip: NETWORK_IP_S
    control.vm.provider "virtualbox" do |v|
      v.name = "azgaouaS"
      v.cpus = VM_CPUS
      v.memory = VM_MEMORY
    end
    control.vm.provision "shell", path: "scripts/setup_server.sh"
  end
  # ... worker VM similarly ...
end
```

| Directive | Meaning |
|---|---|
| `config.vm.box` | Base box image name |
| `config.vm.box_url` | URL to download the box if not present |
| `config.vm.hostname` | VM hostname |
| `config.vm.network` | Network interface (private_network with static IP) |
| `config.vm.provider` | Provider-specific settings (CPU, RAM) |
| `config.vm.provision "shell"` | Run a shell script on first boot |

### Common Vagrant commands
```bash
vagrant up              # Create and provision VMs
vagrant status          # Show VM states
vagrant ssh azgaouaS    # SSH into a VM
vagrant reload          # Restart VMs
vagrant destroy -f      # Delete VMs
vagrant provision       # Re-run provisioners
```

---

## 11. Argo CD — GitOps Continuous Deployment

**Argo CD** is a declarative, GitOps continuous delivery tool for Kubernetes. It watches a Git repository and syncs the cluster state to match the manifests in Git.

### GitOps principles
1. Declarative config (K8s YAML in Git)
2. Versioned (Git is the source of truth)
3. Pulled automatically (Argo CD pulls from Git, not pushed)
4. Reconciled continuously (drift detection & auto-sync)

### Part 3 workflow
1. Install Argo CD in namespace `argocd`
2. Create namespace `dev` for the application
3. Push manifests (`deployment.yaml`) to a public GitHub repo whose name contains your login
4. Create an `Application` CR pointing Argo CD at that repo/path
5. Argo CD syncs the app into the `dev` namespace
6. Update image tag `v1` → `v2` in Git → Argo CD auto-deploys

### Argo CD Application manifest
```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: playground-app
  namespace: argocd
spec:
  project: default
  source:
    repoURL: https://github.com/aygaoua/azgaoua-INCEPTION_OF_ACHYA2.git
    targetRevision: main
    path: p3/confs
  destination:
    server: https://kubernetes.default.svc
    namespace: dev
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
    - CreateNamespace=true
```

| Field | Purpose |
|---|---|
| `repoURL` | Git repository with the manifests |
| `targetRevision` | Branch/tag/commit to track |
| `path` | Directory within repo containing manifests |
| `destination.server` | `https://kubernetes.default.svc` = this cluster |
| `destination.namespace` | Target namespace (`dev`) |
| `syncPolicy.automated` | Auto-sync, prune removed resources, self-heal drift |
| `CreateNamespace=true` | Auto-create the target namespace if missing |

### Argo CD useful commands
```bash
kubectl get pods -n argocd
kubectl get applications
kubectl get namespace dev
kubectl get pods -n dev
kubectl rollout status deployment/playground-deployment -n dev
```

Access Argo CD UI (port-forward):
```bash
kubectl port-forward svc/argocd-server -n argocd 8080:443
# Then open https://localhost:8080, user=admin, password from secret:
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d
```

---

## 12. Writing Kubernetes Manifests (YAML)

### Anatomy of a manifest
Every manifest has `apiVersion`, `kind`, `metadata`, and `spec`. Multiple objects can be in one file separated by `---`.

### Deployment (recommended for stateless apps)
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app2-deployment
  labels:
    app: app2
spec:
  replicas: 3
  selector:
    matchLabels:
      app: app2
  template:
    metadata:
      labels:
        app: app2
    spec:
      containers:
      - name: app2
        image: nginx:alpine
        ports:
        - containerPort: 80
        resources:
          requests:
            memory: "64Mi"
            cpu: "100m"
          limits:
            memory: "128Mi"
            cpu: "250m"
```

### Key Deployment fields
| Field | Meaning |
|---|---|
| `replicas` | Desired number of Pods |
| `selector.matchLabels` | Which Pods this Deployment manages (must match template labels) |
| `template` | Pod template (labels + container specs) |
| `containers[].image` | Container image (e.g., `nginx:alpine`, `wil42/playground:v1`) |
| `containers[].ports.containerPort` | Port inside container |
| `resources.requests/limits` | CPU/Memory guarantees and ceilings |

### YAML tips
- Use `---` to separate multiple documents in one file.
- Indentation is significant (spaces, not tabs).
- `spec.selector.matchLabels` and `spec.template.metadata.labels` must match exactly.
- `metadata.labels` on the Deployment object itself are optional but good for organization.

### Image pull policy
- `IfNotPresent` (default): pull only if not already on node.
- `Always`: always pull (use `:latest` cautiously).
- `Never`: never pull; use only local images.

---

## 13. Writing Provisioning/Deploy Scripts

### Bash script best practices
```bash
#!/bin/bash
set -euo pipefail   # Exit on error, unset vars, pipe failures

echo ">>> Step description..."
command
```
| Option | Meaning |
|---|---|
| `set -e` | Exit immediately if a command fails |
| `set -u` | Treat unset variables as errors |
| `set -o pipefail` | Pipeline fails if any command in it fails |

### K3s server script (project: `p1/scripts/setup_server.sh`)
1. `apt-get update` + install prerequisites (`curl`, `ca-certificates`, `gnupg`, `lsb-release`)
2. Install K3s server via `curl -sfL https://get.k3s.io | sh -s - server <flags>`
3. Wait for `kubectl get nodes` to succeed
4. Symlink `kubectl` to `/usr/bin/kubectl`
5. Save the node token to a synced folder (`/vagrant`) so the worker can join

### K3s worker script (project: `p1/scripts/setup_worker.sh`)
1. Install prerequisites
2. Install K3s agent with `--server`, `--token`, `--node-ip`
3. Verify node joined (`kubectl get nodes` on server)

### Deploy script (project: `p2/scripts/deploy_apps.sh`)
```bash
#!/bin/bash
set -e
kubectl apply -f ../confs/
kubectl rollout status deployment/app1-deployment
kubectl rollout status deployment/app2-deployment
kubectl rollout status deployment/app3-deployment
```

### K3d + Argo CD scripts (Part 3)
- `install-packages.sh`: install Docker, k3d, kubectl, argocd CLI
- `setup-k3d.sh`: create cluster, apply namespace-dev.yaml + deployment.yaml
- `setup-argocd.sh`: install Argo CD, create Application CR, wait for sync

---

## 14. Project File Conventions (this repo)

```
inception-of-things/
├── p1/                 # Part 1: K3s + Vagrant (2 VMs)
│   ├── Vagrantfile
│   ├── scripts/
│   │   ├── setup_server.sh   # K3s server on azgaouaS (.110)
│   │   └── setup_worker.sh   # K3s agent on azgaouaSW (.111)
│   └── confs/                # K3s config files
├── p2/                 # Part 2: K3s + 3 apps + Ingress (1 VM)
│   ├── Vagrantfile
│   ├── scripts/
│   │   └── deploy_apps.sh
│   └── confs/
│       ├── app1-deployment.yaml
│       ├── app2-deployment.yaml
│       ├── app3-deployment.yaml
│       └── ingress.yaml
├── p3/                 # Part 3: K3d + Argo CD
│   ├── scripts/
│   │   ├── install-packages.sh
│   │   ├── setup-k3d.sh
│   │   └── setup-argocd.sh
│   └── confs/
│       ├── namespace-dev.yaml
│       ├── deployment.yaml
│       └── argocd-app.yaml
└── bonus/              # Bonus: GitLab integration
    ├── scripts/install-gitlab.sh
    └── confs/gitlab-config.yaml
```

### IP / Hostname summary
- `azgaouaS` = `192.168.56.110` (K3s server, Ingress endpoint)
- `azgaouaSW` = `192.168.56.111` (K3s agent)
- Network: `192.168.56.0/24` host-only
- Apps: `app1.com` → app1, `app2.com` → app2 (3 replicas), default → app3
- Image: `nginx:alpine` for apps; `wil42/playground:v1` for Argo CD app
- Argo CD namespaces: `argocd` (Argo CD), `dev` (application)

---

## 15. kubectl Cheat Sheet

```bash
# Cluster info
kubectl cluster-info
kubectl get nodes
kubectl get namespaces
kubectl get pods -A -o wide

# Resources
kubectl get pods,deployments,services,ingresses
kubectl get all -n dev

# Describe / debug
kubectl describe pod <name> -n <ns>
kubectl describe deployment <name> -n <ns>
kubectl describe node <name>
kubectl logs -f <pod> -n <ns>
kubectl exec -it <pod> -n <ns> -- /bin/sh
kubectl port-forward pod/<pod> 8080:80 -n <ns>

# Apply / delete
kubectl apply -f file.yaml
kubectl apply -k kustomization/
kubectl delete -f file.yaml
kubectl delete pod <name> -n <ns>

# Rollouts
kubectl rollout status deployment/<name> -n <ns>
kubectl rollout undo deployment/<name> -n <ns>
kubectl rollout history deployment/<name> -n <ns>

# Config / context
kubectl config current-context
kubectl config use-context <context>
kubectl config view --minify

# Dry run (validate without creating)
kubectl apply -f file.yaml --dry-run=client
kubectl run nginx --image=nginx --dry-run=client -o yaml
```

---

## 16. Troubleshooting & Debugging

| Symptom | Likely cause | Fix / Check |
|---|---|---|
| `kubectl get nodes` NotConnected | K3s not ready yet | Wait, check `systemctl status k3s` |
| Node NotReady | kubelet issue / network | `kubectl describe node`, check CNI |
| Pod CrashLoopBackOff | App crashing | `kubectl logs <pod>`, `kubectl describe pod` |
| Pod ImagePullBackOff | Wrong image/tag or auth | Check image name, registry access |
| Service no Endpoints | Selector mismatch | Check labels match between Service selector and Pod template |
| Ingress returns 404/503 | Ingress controller or backend | Check Traefik/Nginx ingress, service targetPort |
| Host header not routing | curl missing `-H "Host: ..."` | Use `curl -H "Host: app1.com" http://<IP>/` |
| Argo CD OutOfSync | Drift from Git | `kubectl get applications`, check sync status |
| Argo CI degraded | Replica not ready | Check app pods in `dev` namespace |

### Quick debug one-liners
```bash
kubectl get pods --field-selector status.phase=Running -A
kubectl get events --sort-by='.lastTimestamp' -A | tail -20
kubectl top nodes
kubectl top pods -n dev
```

---

## 17. Best Practices

1. **Declarative over imperative:** Prefer `kubectl apply -f` over imperative `kubectl run`.
2. **Always set labels & selectors consistently.** Mismatched labels = Services see no Endpoints.
3. **Use namespaces** to separate environments (dev, staging, prod) and teams.
4. **Set resource requests/limits** on every container to prevent noisy neighbors.
5. **Use liveness & readiness probes** so K8s knows when to restart or route traffic.
6. **Pin image tags** (e.g., `nginx:1.25`, not `nginx:latest`) in production.
7. **Store secrets in Secrets**, not plain ConfigMaps or image env vars.
8. **Keep manifests in Git** — Git is the source of truth (GitOps).
9. **Use `--dry-run=client`** to validate YAML before applying.
10. **Document with comments** in YAML (`#`) and keep scripts idempotent.

---

## Quick Reference: One-line project commands

```bash
# Part 1 — bring up 2-VM K3s cluster
cd p1 && vagrant up
vagrant ssh azgaouaS
kubectl get nodes

# Part 2 — deploy apps and test ingress
cd p2 && vagrant up
vagrant ssh azgaouaS
kubectl apply -f confs/
curl -H "Host: app1.com" http://192.168.56.110/

# Part 3 — k3d + argocd
cd p3 && bash scripts/install-packages.sh
bash scripts/setup-k3d.sh
bash scripts/setup-argocd.sh
kubectl get applications
kubectl get pods -n dev
```

---

*End of Kubernetes Reference Guide. Keep this file handy while writing manifests, scripts, and debugging the cluster.*
