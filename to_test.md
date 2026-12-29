# Inception-of-Things — Test Commands for All Parts

This file contains all commands needed to test every part of the project
(Parts 1, 2, 3 and Bonus), based on `en.subject.pdf` (Version 4.1).

> **Note:** Parts 1 and 2 both use VM `azgaouaS` at `192.168.56.110`.
> Destroy one VM before bringing up the other (they cannot run simultaneously).

---

## 0. Prerequisites

Verify required tooling is installed:

```bash
vagrant --version        # Vagrant 2.4.9+
VBoxManage --version     # VirtualBox
docker --version         # Docker
k3d version              # k3d v5.9.0+
kubectl version --client # kubectl
helm version --short     # Helm (for Bonus)
```

---

## Part 1 — K3s + Vagrant (2 VMs)

**Goal:** Two VMs (`azgaouaS` @ `192.168.56.110` server, `azgaouaSW` @ `192.168.56.111` agent),
K3s server + agent, kubectl, passwordless SSH.

### 1. Bring up Part 1 VMs
```bash
cd /home/aygaoua/Desktop/inception-of-things/p1
vagrant up
```

### 2. Verify from host
```bash
# SSH into server VM
vagrant ssh azgaouaS

# Inside the VM:
kubectl get nodes
# Expect: azgaouaS (Ready, control-plane) + azgaouaSW (Ready, agent)

kubectl cluster-info
```

### 3. Verify passwordless SSH (server → agent)
```bash
# From server VM, SSH to worker without password
ssh vagrant@192.168.56.111
```

### 4. Destroy Part 1 VMs (free resources before Part 2)
```bash
cd /home/aygaoua/Desktop/inception-of-things/p1
vagrant destroy -f
```

---

## Part 2 — K3s + 3 Web Apps with HOST-based Ingress (1 VM)

**Goal:** Single VM `azgaouaS` @ `192.168.56.110`, K3s server, 3 web apps,
HOST-based routing via NGINX Ingress:
- `app1.com` → App 1
- `app2.com` → App 2 (3 replicas)
- default → App 3

### 1. Bring up Part 2 VM
```bash
cd /home/aygaoua/Desktop/inception-of-things/p2
vagrant up
```

### 2. Verify K3s is running
```bash
vagrant ssh azgaouaS
kubectl get nodes
# Expect: azgaouaS (Ready)
```

### 3. Verify apps and ingress
```bash
kubectl get deployments
kubectl get pods -o wide
kubectl get svc
kubectl get ingress
```

### 4. Test HOST-based routing
```bash
# From host machine (or inside VM):
curl -s -H 'Host: app1.com' http://192.168.56.110/
# Expect: App 1 response

curl -s -H 'Host: app2.com' http://192.168.56.110/
# Expect: App 2 response

curl -s http://192.168.56.110/
# Expect: App 3 response (default)

# Verify app2 has 3 replicas:
kubectl get deployment app2-deployment
# Expect: 3/3 ready
```

### 5. Destroy Part 2 VM
```bash
cd /home/aygaoua/Desktop/inception-of-things/p2
vagrant destroy -f
```

---

## Part 3 — K3d + Argo CD Continuous Deployment

**Goal:** K3d cluster (`mycluster`), Argo CD + `dev` namespaces,
app auto-deployed by Argo CD from public GitHub repo, two versions v1/v2.

### 1. Install packages (Docker, k3d, kubectl)
```bash
cd /home/aygaoua/Desktop/inception-of-things/p3/scripts
sudo ./install-packages.sh
```

> After running, log out and back in (or run `newgrp docker`) so Docker group membership takes effect.

### 2. Create K3d cluster
```bash
./setup-k3d.sh
```

### 3. Install Argo CD and deploy app
```bash
./setup-argocd.sh
```

> This creates `argocd` and `dev` namespaces, installs Argo CD, and applies
> `p3/confs/argocd-app.yaml` (points to `https://github.com/aygaoua/INCEPTION_OF_ACHYA2.git`,
> path `p3/confs`, target `main`, namespace `dev`).

### 4. Access Argo CD UI
```bash
# Port-forward Argo CD server
kubectl port-forward svc/argocd-server -n argocd 8080:443

# Get admin password
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo

# Open https://localhost:8080 in browser, login: admin / <password>
```

### 5. Verify Argo CD sync
```bash
kubectl get applications.argoproj.io -n argocd
# Expect: playground-app — SYNC STATUS: Synced, HEALTH STATUS: Healthy

kubectl get pods -n dev
kubectl get deployment -n dev
# Expect: playground-deployment running in dev namespace
```

### 6. Test v1 → v2 via Git push
```bash
cd /home/aygaoua/Desktop/inception-of-things

# Switch image to v2
sed -i 's/wil42\/playground:v1/wil42\/playground:v2/g' p3/confs/deployment.yaml

# Commit and push
git add p3/confs/deployment.yaml
git commit -m "chore(p3): switch playground app to v2"
git push origin main

# Argo CD should auto-sync (selfHeal) — verify:
kubectl get deployment -n dev -o wide
# Expect: image updated to wil42/playground:v2
```

### 7. Restore to v1 (optional)
```bash
sed -i 's/wil42\/playground:v2/wil42\/playground:v1/g' p3/confs/deployment.yaml
git add p3/confs/deployment.yaml
git commit -m "chore(p3): restore playground app to v1"
git push origin main
```

---

## Bonus — Local GitLab Integration

**Goal:** GitLab installed locally in `gitlab` namespace, integrated with K3d cluster.

> Only assessed if mandatory parts (1, 2, 3) are flawless.

### 1. Prerequisites: Helm
```bash
# Install Helm if not present
curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
```

### 2. Install GitLab
```bash
cd /home/aygaoua/Desktop/inception-of-things/bonus/scripts
./install-gitlab.sh
```

### 3. Verify GitLab
```bash
kubectl get ns gitlab
kubectl get pods -n gitlab
kubectl get svc -n gitlab

# Get root password:
kubectl -n gitlab get secret gitlab-gitlab-initial-root-password -o jsonpath='{.data.password}' | base64 -d; echo

# Port-forward to access GitLab UI:
kubectl port-forward svc/gitlab -n gitlab 8080:80
# Open http://localhost:8080, login: root / <password>
```

### 4. Verify Part 3 namespaces still exist
```bash
kubectl get ns argocd dev gitlab
```

---

## Quick Reference — All `kubectl` Verification Commands

```bash
# Part 1 (from VM):
kubectl get nodes                    # 2 nodes Ready

# Part 2 (from VM):
kubectl get nodes                    # 1 node Ready
kubectl get ingress                  # ingress with app1.com, app2.com, default
kubectl get deployment app2-deployment  # 3/3 replicas

# Part 3:
kubectl get applications.argoproj.io -n argocd   # playground-app Synced
kubectl get pods -n dev                          # playground pod running
kubectl get ns                                   # argocd, dev present

# Bonus:
kubectl get ns gitlab                            # gitlab namespace present
kubectl get pods -n gitlab                       # GitLab pods running
```

---

## Cleanup

```bash
# Destroy Part 1 VMs:
cd p1 && vagrant destroy -f

# Destroy Part 2 VM:
cd p2 && vagrant destroy -f

# Delete Part 3 K3d cluster:
k3d cluster delete mycluster

# Delete Bonus GitLab (optional):
kubectl delete namespace gitlab
```
