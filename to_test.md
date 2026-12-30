# Inception of Things — Test Guide

Commands below cover mandatory Parts 1–3 and the optional bonus. Run them from the repository root unless stated otherwise.

> **VM sequencing:** P1 and P2 both claim `192.168.56.110`; destroy one before starting the other. Destroy P2 before using the host for P3/Bonus if resources are limited.
>
> P3 requires the configured GitHub repository to be publicly fetchable by Argo CD. Check this before testing GitOps:
> ```bash
> git ls-remote https://github.com/aygaoua/INCEPTION_OF_ACHYA2.git main
> ```

## Prerequisites

P1 and P2 download the official Rocky Linux 10.3 VirtualBox box and verify its checksum. The host CPU must support x86-64-v3. Each P1 VM uses one CPU and 1024 MiB of RAM. The single P2 VM uses two CPUs and 2048 MiB of RAM for Traefik and the five application pods. Vagrant copies files over SSH. P1 stores its generated worker token under the ignored `p1/.vagrant/` directory. Keep that directory private.

If `vagrant ssh` exits with code 255 immediately after the first boot, Rocky can temporarily delay new connections from the VirtualBox NAT address after Vagrant’s SSH probes time out. Allow up to three minutes after the probes and retry. Keep the existing VM running.

For the subject’s naming rule the VM names use `aygaoua`. The public repository name also needs a team login. If renaming the GitHub repository to `aygaoua-inception-of-things`, first use GitHub Settings, then update both `origin` and the `repoURL` in `p3/confs/argocd-app.yaml` to the new URL and commit the manifest. Keep the existing URL until the new repository is publicly reachable.

```bash
vagrant --version
VBoxManage --version
docker info
k3d version
kubectl version --client
python3 --version # bonus only
```

## Part 1 — K3s with Vagrant

### Start and verify

```bash
cd p1
vagrant up --no-parallel
vagrant status
vagrant ssh aygaouaS -c 'sudo systemctl is-active k3s; sudo kubectl get --raw=/readyz; echo; sudo kubectl get nodes -o wide'
vagrant ssh azgaouSW -c 'sudo systemctl is-active k3s-agent; ip -brief address'
```

Expect both services to be active, the API readiness result to be `ok`, and two `Ready` nodes at `192.168.56.110` and `192.168.56.111`. `vagrant ssh aygaouaS` and `vagrant ssh aygaouaSW` from the host should connect without a password.

### Clean up before P2

```bash
vagrant destroy -f
cd ..
```

## Part 2 — K3s apps and host-based Ingress

### Start and verify

```bash
cd p2
vagrant up
vagrant ssh aygaouaS -c 'sudo systemctl is-active k3s; sudo kubectl get nodes -o wide; sudo kubectl get ingress; sudo kubectl get deployments'
```

Test the Ingress from the host:

```bash
curl -fsS -H 'Host: app1.com' http://192.168.56.110/
curl -fsS -H 'Host: app2.com' http://192.168.56.110/
curl -fsS -H 'Host: unknown.example' http://192.168.56.110/
curl -fsS http://192.168.56.110/
```

Expected responses contain App 1, App 2, App 3, and App 3 respectively. Confirm app 2 has three ready replicas:

```bash
vagrant ssh aygaouaS -c 'sudo kubectl rollout status deployment/app1-deployment --timeout=180s; sudo kubectl rollout status deployment/app2-deployment --timeout=180s; sudo kubectl rollout status deployment/app3-deployment --timeout=180s; sudo kubectl get deployment app2-deployment'
```

### Clean up before P3

```bash
vagrant destroy -f
cd ..
```

## Part 3 — K3d and Argo CD

### Set up the cluster

Install dependencies only if they are missing. The install script requires administrator privileges; after adding a user to the Docker group, start a new login session before using Docker.

```bash
sudo ./p3/scripts/install-packages.sh
./p3/scripts/setup-k3d.sh
./p3/scripts/setup-argocd.sh
```

Wait for the cluster and Argo CD components:

```bash
kubectl get nodes
kubectl wait -n argocd --for=condition=Ready pod --all --timeout=600s
kubectl get namespaces argocd dev
kubectl -n argocd get application playground-app
kubectl -n dev rollout status deployment/playground-deployment --timeout=180s
```

Expected: both K3d nodes are `Ready`, all Argo CD pods are ready, and `playground-app` is `Synced` / `Healthy`.

The app is exposed on host port 8888:

```bash
kubectl -n dev get service playground-service
curl -fsS http://localhost:8888/
```

The response should match the version on GitHub, currently `v2`. To access the Argo CD UI, run this in a separate terminal:

```bash
kubectl -n argocd port-forward service/argocd-server 8080:443
```

Then open `https://localhost:8080`. The initial admin password can be read with:

```bash
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
```

### Verify the v1 → v2 GitOps update

First ensure the working tree is clean and that the repository is publicly fetchable. The following baseline step is needed only if `deployment.yaml` currently contains v2:

```bash
sed -i 's#wil42/playground:v2#wil42/playground:v1#' p3/confs/deployment.yaml
git add p3/confs/deployment.yaml
git commit -m 'Set playground to v1'
git push origin main
```

Wait for Argo CD to serve v1 before pushing the next commit. If both pushes happen before reconciliation, Argo CD may skip v1.

```bash
kubectl -n argocd annotate application playground-app argocd.argoproj.io/refresh=hard --overwrite
kubectl -n argocd wait --for=jsonpath='{.status.sync.revision}'="$(git rev-parse HEAD)" application/playground-app --timeout=300s
kubectl -n dev rollout status deployment/playground-deployment --timeout=180s
curl -fsS http://localhost:8888/
```

After the response shows v1, switch to v2 and push the change.

```bash
sed -i 's#wil42/playground:v1#wil42/playground:v2#' p3/confs/deployment.yaml
git add p3/confs/deployment.yaml
git commit -m 'Update playground to v2'
git push origin main
```

Argo CD syncs automatically. For an immediate refresh, use:

```bash
kubectl -n argocd annotate application playground-app argocd.argoproj.io/refresh=hard --overwrite
kubectl -n argocd get application playground-app -w
```

`-w` continues watching; press **Ctrl+C** after it reports `Synced` and `Healthy`. Then verify the rollout and response:

```bash
kubectl -n dev rollout status deployment/playground-deployment --timeout=180s
kubectl -n dev get deployment playground-deployment -o jsonpath='{.spec.template.spec.containers[0].image}'; echo
curl -fsS http://localhost:8888/
kubectl -n argocd get application playground-app
```

Expected: image `wil42/playground:v2`, response message `v2`, and Argo CD `Synced` / `Healthy`.

## Bonus — Local GitLab

Leave P3 running. The installer uses the official GitLab CE container, a 10 GiB persistent volume and a cluster-only Service. It needs spare RAM for GitLab and the Rails console. Installation can take several minutes. The scripts use the `k3d-mycluster` context.

```bash
./bonus/scripts/install-gitlab.sh
kubectl -n gitlab get pods,svc,pvc
kubectl -n argocd get application playground-app -o jsonpath='{.spec.source.repoURL}'; echo
```

The local repository is `http://gitlab.gitlab.svc.cluster.local/root/iot-playground.git`. The installer creates a public project inside the cluster containing only the P3 manifests. It updates the Application manifest in that copy to keep Argo CD on GitLab. It creates a short-lived local admin token for the API and revokes it after use.

### Demonstrate automatic version changes

```bash
./bonus/scripts/gitops.py gitlab v1
./bonus/scripts/gitops.py gitlab v2
```

Each command commits the requested version to local GitLab if needed, refreshes Argo CD and checks the synced revision, health and HTTP response on port 8888. GitHub stays unchanged.

To open GitLab from the host, keep this running in another terminal.

```bash
kubectl -n gitlab port-forward svc/gitlab 8929:80
```

Open [the project](http://localhost:8929/root/iot-playground). The initial login is `root`. To retrieve the initial password privately before GitLab removes the file, run `kubectl -n gitlab exec deploy/gitlab -- cat /etc/gitlab/initial_root_password`. Store it securely.

### Switch back to P3

```bash
./bonus/scripts/gitops.py github
```

Run `./bonus/scripts/gitops.py gitlab` to use the existing local project again.

## Cleanup

Destroy each Vagrant environment from its own directory when finished. For the bonus, switch back to GitHub before stopping GitLab.

```bash
kubectl -n gitlab scale deployment/gitlab --replicas=0
```

The volume survives scaling down. Running the installer again starts GitLab. Deleting the namespace or running `k3d cluster delete mycluster` removes local GitLab data, so export anything you need first.
