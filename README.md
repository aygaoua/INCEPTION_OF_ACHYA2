# Inception-of-Things (IoT)

A System Administration project introducing Kubernetes using **K3s**, **K3d**, **Vagrant**, and **Argo CD**.

See the [subject](en.subject.pdf) and [step-by-step test guide](to_test.md).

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
│   └── scripts/
│       ├── setup_server.sh      # K3s server setup on azgaouaS
│       └── setup_worker.sh      # K3s agent setup on azgaouaSW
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
| Resources | 1 CPU, 1024 MiB RAM |
| SSH | Passwordless SSH on both machines |
| Vagrantfile | Must specify `config.vm.box_url` (distribution image or self-built box) |
| kubectl | Must be installed |

### Network

- Dedicated network interface with dedicated IP
- Private network: `192.168.56.0/24` (host-only)

### Getting Started (Part 1)

Both Vagrantfiles use the official Rocky Linux 10.3 VirtualBox image with a pinned checksum. K3s uses SQLite on the single server. The agent gets its own join secret over SSH. Vagrant keeps a private copy under `p1/.vagrant/`.

```bash
cd p1
vagrant up --no-parallel
vagrant ssh azgaouaS -c 'sudo kubectl get nodes -o wide'
```

Destroy the P1 VMs before starting P2 because both parts use the same server name and private IP.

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

From the repository root, run `cd p2 && vagrant up`. Vagrant transfers the manifests over SSH. K3s installs Traefik and the deployment script verifies all three NGINX applications, including the fallback route.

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

## Switch between GitHub and local GitLab

Start with P3 running. The bonus installer provisions GitLab CE with persistent storage and copies the three P3 manifests into a local project. The version commands commit changes to local GitLab, then check the revision and response served on port 8888.

```bash
./bonus/scripts/install-gitlab.sh
./bonus/scripts/gitops.py gitlab v1
./bonus/scripts/gitops.py gitlab v2
./bonus/scripts/gitops.py github
```

See [the test guide](to_test.md) for GitLab browser access, cleanup and the public repository naming requirement.
