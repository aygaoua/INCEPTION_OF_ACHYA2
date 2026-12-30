# Inception-of-Things (IoT) — Deep Dive Reference

**Project:** System Administration exercise on Kubernetes  
**Subject:** `/home/azgaoua/films/en.subject.pdf` (Version 4.1)  
**Your login:** `azgaoua`  
**Hostnames:** `azgaouaS` (server), `azgaouaSW` (server-worker)

---

## Table of Contents

1. [Project Overview](#project-overview)
2. [Repository Structure & Submission Rules](#repository-structure)
3. [Part 1: K3s and Vagrant](#part-1-k3s-and-vagrant)
   - [Vagrantfile Explained](#vagrantfile-explained)
   - [setup_server.sh Explained](#setup_server-sh-explained)
   - [setup_worker.sh Explained](#setup_worker-sh-explained)
   - [K3s Server vs Agent](#k3s-server-vs-agent)
   - [K3s Token & Node Join](#k3s-token--node-join)
4. [Part 2: K3s and Three Simple Applications](#part-2-k3s-and-three-simple-applications)
   - [Vagrantfile for P2](#vagrantfile-for-p2)
   - [setup_k3s.sh Explained](#setup_k3s-sh-explained)
   - [deploy_apps.sh Explained](#deploy_apps-sh-explained)
   - [Kubernetes Manifests Deep Dive](#kubernetes-manifests-deep-dive)
   - [Ingress & HOST-Based Routing](#ingress--host-based-routing)
   - [Testing the Applications](#testing-the-applications)
5. [Part 3: K3d and Argo CD](#part-3-k3d-and-argo-cd)
   - [install-packages.sh Explained](#install-packages-sh-explained)
   - [setup-k3d.sh Explained](#setup-k3d-sh-explained)
   - [setup-argocd.sh Explained](#setup-argocd-sh-explained)
   - [K3d vs K3s](#k3d-vs-k3s)
   - [Argo CD Deep Dive](#argo-cd-deep-dive)
   - [GitHub Repository Requirements](#github-repository-requirements)
   - [Application Versioning (v1 → v2)](#application-versioning-v1---v2)
6. [Bonus: GitLab Integration](#bonus-gitlab-integration)
7. [Common Commands Cheat Sheet](#common-commands-cheat-sheet)
8. [Troubleshooting](#troubleshooting)
9. [Evaluation Checklist](#evaluation-checklist)

---

## Project Overview

**Inception-of-Things (IoT)** is a minimal introduction to Kubernetes. The subject states: *"This tool is too complex to be mastered in a single subject."* You will learn:

1. Setting up virtual machines with **Vagrant**
2. Installing **K3s** (lightweight Kubernetes) on VMs
3. Using **kubectl** to manage the cluster
4. Deploying applications with **Ingress** for traffic routing
5. Using **K3d** to run K3s in Docker
6. Setting up **Argo CD** for continuous deployment (GitOps)
7. (Bonus) Integrating **GitLab** with your cluster

### Key Constraints from Subject

| Constraint | Requirement |
|------------|-------------|
| Everything in a VM | All work must be done inside virtual machines |
| Config file locations | `p1/`, `p2/`, `p3/`, `bonus/` folders at repo root |
| Scripts location | `scripts/` subfolder in each part |
| Configs location | `confs/` subfolder in each part |
| Box URL | `Vagrantfile` must specify `config.vm.box_url` pointing to distribution image |
| SSH | Passwordless SSH on all machines |
| Resources | 1 CPU, 512 MB RAM (or 1024 MB) per VM |

---

## Repository Structure & Submission Rules

```
inception-of-things/
├── p1/                 # Part 1: K3s and Vagrant (MANDATORY)
│   ├── Vagrantfile
│   ├── scripts/
│   │   ├── setup_server.sh      # K3s server install + kubectl + token
│   │   └── setup_worker.sh      # K3s agent install + join cluster
│   └── confs/                 # K3s config files, manifests, etc.
├── p2/                 # Part 2: K3s and 3 Apps (MANDATORY)
│   ├── Vagrantfile
│   ├── scripts/
│   │   ├── setup_k3s.sh         # K3s server + NGINX Ingress
│   │   └── deploy_apps.sh       # Deploy 3 apps + Ingress
│   └── confs/
│       ├── app1-deployment.yaml # App 1: ConfigMap + Deployment + Service
│       ├── app2-deployment.yaml # App 2: 3 replicas, ConfigMap + Deployment + Service
│       ├── app3-deployment.yaml # App 3: Default app, ConfigMap + Deployment + Service
│       └── ingress.yaml         # HOST-based routing rules
├── p3/                 # Part 3: K3d + Argo CD (MANDATORY)
│   ├── scripts/
│   │   ├── install-packages.sh  # Docker, K3d, kubectl install
│   │   ├── setup-k3d.sh         # Create K3d cluster
│   │   └── setup-argocd.sh      # Install Argo CD
│   └── confs/
│       ├── namespace-dev.yaml   # dev namespace manifest
│       ├── deployment.yaml      # App deployment (wil42/playground:v1)
│       └── argocd-app.yaml      # Argo CD Application resource
└── bonus/              # Bonus: GitLab (OPTIONAL)
    ├── scripts/install-gitlab.sh
    └── confs/gitlab-config.yaml
```

### Submission Rules

- Turn in mandatory part in folders: `p1`, `p2`, `p3`
- Turn in bonus in folder: `bonus`
- Only work inside your Git repository will be evaluated
- Evaluation happens on **your computer** during defense
- Scripts go in `scripts/`, configuration files go in `confs/`

---

## Part 1: K3s and Vagrant

### Goal

Set up 2 virtual machines:
- **VM 1 (`azgaouaS`)**: K3s server (controller mode), IP `192.168.56.110`
- **VM 2 (`azgaouaSW`)**: K3s agent mode, IP `192.168.56.111`

Both must have:
- 1 CPU, 512 MB RAM (or 1024 MB)
- Dedicated network interface with dedicated IP
- Passwordless SSH
- K3s installed (server on VM1, agent on VM2)
- `kubectl` installed

---

### Vagrantfile Explained (`p1/Vagrantfile`)

```ruby
Vagrant.configure("2") do |config|
  # VM 1: azgaouaS — K3s Server
  config.vm.define "azgaouaS" do |control|
    control.vm.box = "ubuntu/jammy64"
    control.vm.box_url = "https://cloud-images.ubuntu.com/..."  # REQUIRED by subject
    control.vm.hostname = "azgaouaS"
    control.vm.network "private_network", ip: "192.168.56.110"
    control.vm.provider "virtualbox" do |v|
      v.name = "azgaouaS"
      v.cpus = 1
      v.memory = 512
    end
    control.vm.provision "shell", path: "scripts/setup_server.sh"
  end

  # VM 2: azgaouaSW — K3s Agent
  config.vm.define "azgaouaSW" do |control|
    control.vm.box = "ubuntu/jammy64"
    control.vm.box_url = "https://cloud-images.ubuntu.com/..."  # REQUIRED by subject
    control.vm.hostname = "azgaouaSW"
    control.vm.network "private_network", ip: "192.168.56.111"
    control.vm.provider "virtualbox" do |v|
      v.name = "azgaouaSW"
      v.cpus = 1
      v.memory = 512
    end
    control.vm.provision "shell", path: "scripts/setup_worker.sh"
  end
end
```

#### Key Concepts

| Directive | Purpose |
|-----------|---------|
| `config.vm.box` | The Vagrant box name (e.g., `ubuntu/jammy64`) |
| `config.vm.box_url` | **Mandatory** — URL where the box image comes from. Must point to distribution's official image or a self-built box (Packer). HashiCorp registry is not guaranteed after 2026. |
| `config.vm.hostname` | Sets the VM's hostname (`azgaouaS`, `azgaouaSW`) |
| `config.vm.network "private_network", ip: "..."` | Creates host-only network with static IP |
| `v.cpus` / `v.memory` | CPU and RAM allocation (1 CPU, 512MB or 1024MB) |
| `config.vm.provision "shell", path: "..."` | Runs a shell script during `vagrant up` |

#### Why `box_url` Matters

The subject explicitly says: *"The HashiCorp public box registry is not guaranteed after 2026. Your Vagrantfile must say where the box comes from."* This means you cannot just use `config.vm.box = "ubuntu/jammy64"` — you must also provide `config.vm.box_url` pointing to:
- An image published by the distribution itself (e.g., Ubuntu cloud images), OR
- A box you built yourself (e.g., with Packer)

---

### setup_server.sh Explained (`p1/scripts/setup_server.sh`)

This script runs on the **server VM** (`azgaouaS`).

#### Step-by-Step:

1. **`apt-get update -y`** — Refresh package lists
2. **Install prerequisites** — `curl`, `ca-certificates`, `gnupg`, `lsb-release` (needed for K3s install script)
3. **Install K3s server** — `curl -sfL https://get.k3s.io \| sh -s - server \`
   - `--cluster-init` — Initializes a new cluster (required for multi-node)
   - `--tls-san 192.168.56.110` — Adds the server IP to TLS SANs so `kubectl` can connect via that IP
   - `--advertise-address 192.168.56.110` — The API server advertises itself on this IP
   - `--node-ip 192.168.56.110` — Tells K3s which IP this node uses
   - `--write-kubeconfig-mode 644` — Makes `/etc/rancher/k3s/k3s.yaml` readable by non-root users
4. **Wait for K3s readiness** — Polls `kubectl get nodes` until it succeeds
5. **Install kubectl** — Creates symlink `ln -sf /usr/local/bin/kubectl /usr/bin/kubectl` (K3s bundles kubectl at `/usr/local/bin/`)
6. **Extract node token** — Reads `/var/lib/rancher/k3s/server/node-token` (the join token for agents)
7. **Save token** — Writes token to `/vagrant/node-token.txt` so the worker VM can read it (synced folder)

#### The Node Token

The K3s server generates a shared secret token. Any agent that presents this token to `https://192.168.56.110:6443` can join the cluster. The token is stored at:
```bash
cat /var/lib/rancher/k3s/server/node-token
```

---

### setup_worker.sh Explained (`p1/scripts/setup_worker.sh`)

This script runs on the **worker VM** (`azgaouaSW`).

#### Step-by-Step:

1. **Update packages & install prerequisites** — Same as server
2. **Read node token** — Reads from `/vagrant/node-token.txt` (synced from server VM)
3. **Install K3s agent** — `curl -sfL https://get.k3s.io \| sh -s - agent \`
   - `--server https://192.168.56.110:6443` — Points to the K3s server API endpoint
   - `--token "$TOKEN"` — Uses the node token to authenticate
   - `--node-ip 192.168.56.111` — Sets this node's IP
4. **Install kubectl** — Symlink to K3s bundled kubectl
5. **Wait for node to join** — Polls until `kubectl get nodes` shows both nodes

#### Provisioning Order Matters

Vagrant provisions VMs in the order they are defined in the Vagrantfile. Since `azgaouaS` is defined first, it provisions first and writes the token. Then `azgaouaSW` provisions and reads the token.

---

### K3s Server vs Agent

| Role | Command | Responsibility |
|------|---------|----------------|
| **Server** | `k3s server` | Runs the Kubernetes control plane (API server, scheduler, controller manager, etcd) + runs workloads |
| **Agent** | `k3s agent` | Worker node that runs pods; connects to server via the token |

#### Verification Commands

```bash
# On the server VM:
kubectl get nodes
# Should show:
# NAME         STATUS   ROLES                  AGE   VERSION
# azgaouaS     Ready    control-plane,master   5m    v1.x.x
# azgaouaSW    Ready    <none>                 4m    v1.x.x

# Check node details:
kubectl describe node azgaouaSW
```

---

## Part 2: K3s and Three Simple Applications

### Goal

- Single VM (`azgaouaS`) with K3s server mode at IP `192.168.56.110`
- Deploy 3 web applications
- Route traffic based on **HOST header**:
  - `app1.com` → app1
  - `app2.com` → app2 (must have 3 replicas)
  - Default (any other host) → app3

---

### Vagrantfile for P2 (`p2/Vagrantfile`)

Similar to P1 but with only **one VM**. The key difference is the provisioning runs both `setup_k3s.sh` and `deploy_apps.sh` sequentially.

---

### setup_k3s.sh Explained (`p2/scripts/setup_k3s.sh`)

1. Install K3s server (same as P1 but with `--disable traefik` fallback in case traefik causes issues)
2. Install kubectl
3. **Install NGINX Ingress Controller** — Required for Ingress resources to work:
   ```bash
   kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/baremetal/deploy.yaml
   ```
4. Wait for ingress controller pod to be ready

#### Why NGINX Ingress Controller?

K3s comes with **Traefik** as the default ingress controller. However, the Ingress manifests in this project use `ingressClassName: nginx`, which requires the NGINX Ingress Controller to be installed separately.

---

### deploy_apps.sh Explained (`p2/scripts/deploy_apps.sh`)

Applies all Kubernetes manifests in order:
1. App 1 (ConfigMap + Deployment + Service)
2. App 2 (ConfigMap + Deployment with 3 replicas + Service)
3. App 3 (ConfigMap + Deployment + Service)
4. Ingress resource
5. Waits for all deployments to be ready
6. Prints test commands

---

### Kubernetes Manifests Deep Dive

#### 1. ConfigMap (`app1-config`, `app2-config`, `app3-config`)

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: app1-config
data:
  index.html: |
    <html>
    <body><h1>Hello from App 1</h1></body>
    </html>
```

**Purpose:** Stores the custom HTML content for each app. Instead of building custom Docker images, we mount a ConfigMap into the nginx container to override the default `/usr/share/nginx/html/index.html`.

#### 2. Deployment

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app1-deployment
spec:
  replicas: 1          # App 2 uses replicas: 3
  selector:
    matchLabels:
      app: app1
  template:
    metadata:
      labels:
        app: app1
    spec:
      containers:
      - name: app1
        image: nginx:alpine
        ports:
        - containerPort: 80
        volumeMounts:
        - name: app1-html
          mountPath: /usr/share/nginx/html/index.html
          subPath: index.html     # Mounts only the index.html file, not the whole directory
      volumes:
      - name: app1-html
        configMap:
          name: app1-config
```

**Key fields:**
- `replicas` — Number of pod copies (app2 has 3, others have 1)
- `selector.matchLabels` — How the Deployment finds its pods
- `template.metadata.labels` — Labels applied to pods (must match selector)
- `subPath` — Mounts a single file from a ConfigMap instead of the entire volume

#### 3. Service

```yaml
apiVersion: v1
kind: Service
metadata:
  name: app1-service
spec:
  type: ClusterIP
  selector:
    app: app1
  ports:
  - port: 80        # Port on the Service
    targetPort: 80  # Port on the container
```

**Purpose:** Provides a stable IP and DNS name (`app1-service`) that load-balances traffic to the pods. Ingress routes to Services, not directly to Pods.

#### 4. Ingress (`ingress.yaml`)

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: apps-ingress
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

**How routing works:**
- Client sends HTTP request with `Host: app1.com` header → Ingress routes to `app1-service`
- Client sends `Host: app2.com` → routes to `app2-service`
- Any other host (or IP address directly) → routes to `app3-service` (default)

---

### Testing the Applications

```bash
# From your host machine or any machine on the network:

# App 1
curl -H "Host: app1.com" http://192.168.56.110/
# Expected: "Hello from App 1"

# App 2
curl -H "Host: app2.com" http://192.168.56.110/
# Expected: "Hello from App 2"

# App 3 (default)
curl http://192.168.56.110/
curl -H "Host: random.com" http://192.168.56.110/
# Expected: "Hello from App 3"

# Check app2 has 3 replicas:
kubectl get deployment app2-deployment
# Should show READY: 3/3
```

---

## Part 3: K3d and Argo CD

### Goal

- Install **K3d** on your VM (no Vagrant — directly on the VM)
- Need Docker for K3d to work
- Write a script to install all packages
- Create 2 namespaces: `argocd` and `dev`
- Deploy an app auto-synced by Argo CD from a public GitHub repo
- App must have 2 versions (v1, v2)

---

### install-packages.sh Explained (`p3/scripts/install-packages.sh`)

This script installs everything needed for K3d:

1. **Docker** — K3d runs K3s inside Docker containers. Installs Docker CE from the official Docker repository.
2. **kubectl** — Kubernetes CLI for managing the cluster.
3. **K3d** — Wrapper that runs K3s in Docker. Installed via the official install script.

**Important:** The subject says *"You will need Docker for K3d to work, and probably some other software as well. Therefore, you must write a script to install all the necessary packages and tools during your defense."*

This script is what you show during your defense to prove you can install everything from scratch.

---

### setup-k3d.sh Explained (`p3/scripts/setup-k3d.sh`)

Creates a K3d cluster:

```bash
k3d cluster create mycluster \
  --agents 1 \
  --port "80:80@loadbalancer" \
  --port "443:443@loadbalancer" \
  --port "8888:8888@loadbalancer"
```

| Flag | Meaning |
|------|---------|
| `--agents 1` | Runs 1 worker node (plus 1 server by default) |
| `--port "80:80@loadbalancer"` | Maps host port 80 to the K3d loadbalancer (for HTTP ingress) |
| `--port "443:443@loadbalancer"` | Maps host port 443 (HTTPS) |
| `--port "8888:8888@loadbalancer"` | Maps port 8888 (used by wil42/playground app) |

---

### setup-argocd.sh Explained (`p3/scripts/setup-argocd.sh`)

1. Creates `argocd` and `dev` namespaces
2. Installs Argo CD from the official manifest:
   ```bash
   kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
   ```
3. Waits for Argo CD server pod to be ready

**After running this, you need to:**
1. Port-forward Argo CD server: `kubectl port-forward svc/argocd-server -n argocd 8080:443`
2. Get admin password: `kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' \| base64 -d`
3. Log in to Argo CD UI at `https://localhost:8080` (user: `admin`, password: from above)

---

### K3d vs K3s

| Feature | K3s | K3d |
|---------|-----|-----|
| What it is | Lightweight Kubernetes distribution | Wrapper that runs K3s inside Docker |
| Installation | `curl -sfL https://get.k3s.io \| sh -` | `curl -s https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh \| bash` |
| VM needed | Yes (runs directly on Linux) | Needs Docker (runs K3s in Docker containers) |
| Use case | Production, bare metal, VMs | Local development, testing, CI |
| Nodes | Real VMs/machines | Docker containers |

---

### Argo CD Deep Dive

**Argo CD** is a declarative, GitOps continuous delivery tool for Kubernetes. It watches a Git repository and automatically syncs the cluster to match the desired state defined in Git.

#### Components

| Component | Namespace | Purpose |
|-----------|-----------|---------|
| `argocd-server` | argocd | API server and UI |
| `argocd-repo-server` | argocd | Fetches manifests from Git |
| `argocd-application-controller` | argocd | Monitors and syncs applications |
| `argocd-dex` | argocd | OIDC authentication |
| `argocd-redis` | argocd | Cache |

#### Argo CD Application Resource (`argocd-app.yaml`)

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
```

| Field | Meaning |
|-------|---------|
| `repoURL` | Git repository URL containing the manifests |
| `targetRevision` | Branch or tag to track (e.g., `main`) |
| `path` | Directory in the repo where manifests live |
| `destination.server` | `https://kubernetes.default.svc` means the local cluster |
| `destination.namespace` | Where to deploy the app (`dev`) |
| `automated.prune` | Delete resources removed from Git |
| `automated.selfHeal` | Auto-correct drift (if someone changes the cluster manually) |

#### Version Switching Workflow (v1 → v2)

1. **Initial state:** `deployment.yaml` has `image: wil42/playground:v1`
2. **Argo CD syncs:** Deploys v1 to the `dev` namespace
3. **Change version:** Edit `deployment.yaml` to `image: wil42/playground:v2`
4. **Commit and push:** `git commit -am "v2"` + `git push`
5. **Argo CD detects change:** Within seconds, Argo CD pulls the new manifest and rolls out v2
6. **Verify:** `curl http://localhost:8888/` returns `{"status":"ok", "message": "v2"}`

#### wil42/playground App

- Available on Docker Hub: `https://hub.docker.com/r/wil42/playground`
- Uses port 8888
- Two versions available as tags: `v1` and `v2`
- Returns JSON: `{"status":"ok", "message": "v1"}` or `{"status":"ok", "message": "v2"}`

---

### GitHub Repository Requirements

From the subject:
- Create a **public** repository on GitHub
- Push your configuration files there
- **Repository name MUST contain a group member's login** (e.g., `azgaoua-inception`, `inception-azgaoua`, etc.)
- You are free to organize it however you like

The Argo CD Application's `repoURL` must point to this repository.

---

## Bonus: GitLab Integration

From the subject (Chapter V):

> *"The following bonus task is intended to be useful: add Gitlab to the lab you completed in Part 3. Beware this bonus is complex. The latest version available of Gitlab from the official website is expected."*

### Requirements

| Item | Specification |
|------|--------------|
| GitLab version | Latest official version |
| Runs locally | GitLab instance on your VM/cluster |
| Configured for cluster | GitLab must work with your K3d cluster |
| Namespace | Dedicated `gitlab` namespace |
| Compatibility | Everything from Part 3 must work with local GitLab |
| Submission | Folder `bonus/` at repo root |

### Note

*"The bonus part will only be assessed if the mandatory part is flawless. Flawless means the mandatory part has been fully completed and functions without issues."*

**Focus on completing P1, P2, and P3 perfectly before attempting the bonus.**

---

## Common Commands Cheat Sheet

### Vagrant

```bash
cd p1/
vagrant up                    # Create and provision both VMs
vagrant ssh azgaouaS          # SSH into server VM
vagrant ssh azgaouaSW         # SSH into worker VM
vagrant status                # Check VM states
vagrant halt                  # Stop VMs
vagrant destroy               # Delete VMs
vagrant reload                # Restart VMs
```

### kubectl / Kubernetes

```bash
kubectl get nodes             # List all cluster nodes
kubectl get pods -A           # List all pods in all namespaces
kubectl get pods -n dev       # List pods in dev namespace
kubectl get svc               # List services
kubectl get ingress           # List ingress resources
kubectl get deployments       # List deployments
kubectl rollout status deployment/<name>  # Wait for rollout
kubectl describe pod <name>   # Debug a pod
kubectl logs <pod-name>       # View pod logs
kubectl apply -f <file.yaml>  # Apply a manifest
kubectl delete -f <file.yaml> # Delete resources
```

### K3d

```bash
k3d cluster list              # List clusters
k3d cluster create mycluster  # Create a cluster
k3d cluster delete mycluster  # Delete a cluster
k3d cluster start mycluster   # Start a cluster
k3d cluster stop mycluster    # Stop a cluster
```

### Argo CD

```bash
kubectl get ns                # Should show argocd and dev
kubectl get pods -n argocd    # Argo CD components
kubectl get pods -n dev       # Your application pods
kubectl port-forward svc/argocd-server -n argocd 8080:443
# Get admin password:
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d
```

### Testing App Access

```bash
# Part 2:
curl -H "Host: app1.com" http://192.168.56.110/
curl -H "Host: app2.com" http://192.168.56.110/
curl http://192.168.56.110/   # default → app3

# Part 3:
curl http://localhost:8888/   # wil42/playground (after port-forward or direct access)
```

---

## Troubleshooting

### Problem: Vagrant box not found / boot fails

**Solution:** Make sure `config.vm.box_url` points to a valid URL. For Ubuntu 22.04:
```
https://cloud-images.ubuntu.com/releases/22.04/release/ubuntu-22.04-server-cloudimg-amd64-vagrant.box
```

### Problem: Worker node doesn't join cluster

**Solution:** Check that:
1. Server VM is fully provisioned before worker starts
2. `/vagrant/node-token.txt` exists and contains the correct token
3. Both VMs are on the same private network (`192.168.56.0/24`)
4. Firewall isn't blocking port 6443

### Problem: `kubectl: command not found`

**Solution:** K3s installs kubectl at `/usr/local/bin/kubectl`. Create a symlink:
```bash
ln -sf /usr/local/bin/kubectl /usr/bin/kubectl
```

### Problem: Ingress returns 404 or default backend

**Solution:**
1. Make sure NGINX Ingress Controller is installed (not Traefik)
2. Check `ingressClassName: nginx` matches the installed controller
3. Verify the Ingress has an IP address: `kubectl get ingress`
4. Test with the correct `Host` header

### Problem: Argo CD Application stuck in "Progressing"

**Solution:**
1. Check the Argo CD server logs: `kubectl logs -n argocd deployment/argocd-application-controller`
2. Verify the repoURL is correct and the repository is public
3. Check that the `path` in the Application points to the correct directory
4. Ensure the manifests in the repo are valid YAML

### Problem: K3d cluster creation fails

**Solution:**
1. Make sure Docker is running: `docker ps`
2. Make sure ports 80, 443, 8888 are not already in use
3. Delete and recreate: `k3d cluster delete mycluster && k3d cluster create mycluster`

---

## Evaluation Checklist

### Part 1 ✅
- [ ] `p1/Vagrantfile` exists with `config.vm.box_url` specified
- [ ] `p1/scripts/setup_server.sh` installs K3s server + kubectl
- [ ] `p1/scripts/setup_worker.sh` installs K3s agent + joins cluster
- [ ] VM 1 hostname = `azgaouaS`, IP = `192.168.56.110`
- [ ] VM 2 hostname = `azgaouaSW`, IP = `192.168.56.111`
- [ ] Both nodes show `Ready` in `kubectl get nodes`
- [ ] Passwordless SSH works on both machines

### Part 2 ✅
- [ ] `p2/Vagrantfile` exists with 1 VM at 192.168.56.110
- [ ] `p2/scripts/setup_k3s.sh` installs K3s + NGINX Ingress
- [ ] `p2/scripts/deploy_apps.sh` deploys all 3 apps
- [ ] `confs/app1-deployment.yaml` — App 1 (1 replica)
- [ ] `confs/app2-deployment.yaml` — App 2 (3 replicas)
- [ ] `confs/app3-deployment.yaml` — App 3 (default)
- [ ] `confs/ingress.yaml` — HOST-based routing
- [ ] `curl -H "Host: app1.com"` returns app1 content
- [ ] `curl -H "Host: app2.com"` returns app2 content
- [ ] Default request returns app3 content

### Part 3 ✅
- [ ] `p3/scripts/install-packages.sh` installs Docker + K3d + kubectl
- [ ] `p3/scripts/setup-k3d.sh` creates K3d cluster
- [ ] `p3/scripts/setup-argocd.sh` installs Argo CD
- [ ] `confs/namespace-dev.yaml` creates `dev` namespace
- [ ] `confs/deployment.yaml` deploys app (v1)
- [ ] `confs/argocd-app.yaml` configures Argo CD sync from GitHub
- [ ] GitHub repo is public and contains login in name
- [ ] Argo CD auto-syncs when version changes (v1 → v2)
- [ ] `curl` confirms version change

### Bonus ⚠️ (only if mandatory is flawless)
- [ ] `bonus/` folder exists
- [ ] GitLab installed locally
- [ ] `gitlab` namespace created
- [ ] Everything from Part 3 works with local GitLab

---

## Suggested Workflow

```
1. Create GitHub repo (name contains "azgaoua")
2. cd p1/ && vagrant up              # Part 1: 2 VMs + K3s
3. Verify kubectl get nodes shows 2 nodes
4. cd p2/ && vagrant up              # Part 2: 1 VM + 3 apps + Ingress
5. Test curl with Host headers
6. On your VM (not Vagrant):         # Part 3: K3d + Argo CD
   - Run install-packages.sh
   - Run setup-k3d.sh
   - Run setup-argocd.sh
   - Apply namespace-dev.yaml
   - Apply deployment.yaml
   - Create Argo CD Application from GitHub
7. Test version switch v1 → v2 via GitHub push
8. (Optional) Attempt bonus GitLab integration
```

---

## Files Reference Summary

| File | Path | Purpose |
|------|------|---------|
| Vagrantfile | `p1/Vagrantfile` | Defines 2 VMs for Part 1 |
| Vagrantfile | `p2/Vagrantfile` | Defines 1 VM for Part 2 |
| setup_server.sh | `p1/scripts/setup_server.sh` | K3s server install + token |
| setup_worker.sh | `p1/scripts/setup_worker.sh` | K3s agent install + join |
| setup_k3s.sh | `p2/scripts/setup_k3s.sh` | K3s + NGINX Ingress install |
| deploy_apps.sh | `p2/scripts/deploy_apps.sh` | Deploys 3 apps + Ingress |
| app1-deployment.yaml | `p2/confs/app1-deployment.yaml` | App 1: ConfigMap + Deploy + Service |
| app2-deployment.yaml | `p2/confs/app2-deployment.yaml` | App 2: 3 replicas + ConfigMap + Deploy + Service |
| app3-deployment.yaml | `p2/confs/app3-deployment.yaml` | App 3: ConfigMap + Deploy + Service |
| ingress.yaml | `p2/confs/ingress.yaml` | HOST-based routing rules |
| install-packages.sh | `p3/scripts/install-packages.sh` | Docker + K3d + kubectl |
| setup-k3d.sh | `p3/scripts/setup-k3d.sh` | Create K3d cluster |
| setup-argocd.sh | `p3/scripts/setup-argocd.sh` | Install Argo CD |
| namespace-dev.yaml | `p3/confs/namespace-dev.yaml` | dev namespace |
| deployment.yaml | `p3/confs/deployment.yaml` | App deployment (wil42/playground:v1) |
| argocd-app.yaml | `p3/confs/argocd-app.yaml` | Argo CD Application resource |
| install-gitlab.sh | `bonus/scripts/install-gitlab.sh` | Bonus: GitLab install |
| gitlab-config.yaml | `bonus/confs/gitlab-config.yaml` | Bonus: GitLab configs |
| README.md | `/README.md` | Project overview |
| readme_deep_dive.md | `/readme_deep_dive.md` | This file |

---

**Good luck with your Inception-of-Things project!** Refer to the subject PDF at `/home/azgaoua/films/en.subject.pdf` for any additional details not covered here.
