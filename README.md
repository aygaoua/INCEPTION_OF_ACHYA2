# Inception-of-Things (IoT)

A System Administration project introducing Kubernetes using **K3s**, **K3d**, **Vagrant**, and **Argo CD**.

> **Subject:** `/home/azgaoua/films/en.subject.pdf` (Version 4.1)

## Project Overview

This project is a minimal introduction to Kubernetes. You will learn to:
1. Set up virtual machines with Vagrant
2. Install and configure K3s (lightweight Kubernetes)
3. Deploy applications with Ingress
4. Use K3d and Argo CD for continuous deployment
5. (Bonus) Integrate GitLab with your cluster

---

## Repository Structure

```
inception-of-things/
├── p1/                 # Part 1: K3s and Vagrant
│   ├── Vagrantfile
│   ├── scripts/
│   │   ├── setup_server.sh      # K3s server setup on azgaouaS
│   │   └── setup_worker.sh      # K3s agent setup on azgaouaSW
│   └── confs/                 # Configuration files
├── p2/                 # Part 2: K3s and three simple applications
│   ├── Vagrantfile
│   ├── scripts/
│   └── confs/                 # K8s manifests, Ingress, etc.
├── p3/                 # Part 3: K3d and Argo CD
│   ├── scripts/
│   └── confs/                 # Argo CD, namespaces, deployment
└── bonus/              # Bonus: GitLab integration
    ├── scripts/
    └── confs/
```

---

## Part 1: K3s and Vagrant

### Requirements

| Item | Specification |
|------|--------------|
| Machines | 2 VMs |
| VM 1 hostname | `azgaouaS` (login + S) |
| VM 1 IP | `192.168.56.110` |
| VM 1 role | K3s **server** (controller mode) |
| VM 2 hostname | `azgaouaSW` (login + SW) |
| VM 2 IP | `192.168.56.111` |
| VM 2 role | K3s **agent** mode |
| Resources | 1 CPU, 512 MB RAM (or 1024 MB) |
| SSH | Passwordless SSH on both machines |
| Vagrantfile | Must specify `config.vm.box_url` (distribution image or self-built box) |
| kubectl | Must be installed |

### Network

- Dedicated network interface with dedicated IP
- Private network: `192.168.56.0/24` (host-only)

### Getting Started (Part 1)

1. Choose a Linux distribution (e.g., Ubuntu, Debian, Rocky Linux)
2. Find the official box URL from the distribution
3. Write `p1/Vagrantfile` with 2 VM definitions
4. Write provisioning scripts to install K3s and kubectl
5. Run `vagrant up` in `p1/`

---

## Part 2: K3s and Three Simple Applications

### Requirements

| Item | Specification |
|------|--------------|
| Machines | 1 VM |
| K3s mode | Server mode |
| IP | `192.168.56.110` |
| Hostname | `azgaouaS` |
| Applications | 3 web applications |
| Access method | Based on HOST header |
| app1.com | → app1 |
| app2.com | → app2 (3 replicas) |
| default | → app3 |
| Ingress | Required for traffic routing |

### Getting Started (Part 2)

1. Single VM with K3s server
2. Deploy 3 simple web apps (e.g., nginx with different content)
3. Create Ingress resource with host-based routing
4. Test with `curl -H "Host: app1.com" http://192.168.56.110/`

---

## Part 3: K3d and Argo CD

### Requirements

| Item | Specification |
|------|--------------|
| Tool | K3d (no Vagrant) |
| Dependencies | Docker + other packages |
| Script | Must exist to install all packages |
| Namespaces | `argocd` and `dev` |
| Application | Auto-deployed by Argo CD |
| Source | Public GitHub repository |
| Repo name | Must contain a group member's login |
| App versions | v1 and v2 |
| Image source | wil42/playground or your own Docker image |

### Getting Started (Part 3)

1. Install Docker and K3d on your VM
2. Create K3d cluster
3. Install Argo CD in `argocd` namespace
4. Create `dev` namespace with your application
5. Push manifests to GitHub
6. Configure Argo CD to sync from GitHub
7. Test version switching (v1 ↔ v2)

---

## Bonus: GitLab Integration

| Item | Specification |
|------|--------------|
| GitLab | Latest official version, runs locally |
| Namespace | `gitlab` |
| Integration | Configure GitLab to work with your cluster |
| Compatibility | Everything from Part 3 must work with local GitLab |

---

## Submission Checklist

- [ ] `p1/Vagrantfile` exists with box_url specified
- [ ] `p1/scripts/` has provisioning scripts
- [ ] `p1/confs/` has K3s config files
- [ ] `p2/Vagrantfile` exists
- [ ] `p2/scripts/` and `p2/confs/` populated
- [ ] `p3/scripts/` has package install script
- [ ] `p3/confs/` has K3d/Argo CD manifests
- [ ] Public GitHub repository created with login in name
- [ ] `bonus/` populated (only if mandatory is flawless)

---

## Useful Commands

```bash
# Check network interfaces
ip a

# SSH into VMs
vagrant ssh azgaouaS
vagrant ssh azgaouaSW

# Check K3s nodes
kubectl get nodes

# Check pods
kubectl get pods -A

# Test app access
curl -H "Host: app1.com" http://192.168.56.110/
curl -H "Host: app2.com" http://192.168.56.110/
curl http://192.168.56.110/  # default → app3

# K3d cluster
k3d cluster list
k3d cluster create mycluster

# Argo CD
kubectl get ns
kubectl get pods -n dev
kubectl get pods -n argocd
```

---

## Next Steps

1. **Choose your Linux distribution** and find its official Vagrant box URL
2. **Create `p1/Vagrantfile`** - see the example in the subject document
3. **Write provisioning scripts** for K3s server and agent installation
4. **Test with `vagrant up`** in the `p1/` directory
