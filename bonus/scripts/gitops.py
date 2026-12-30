#!/usr/bin/env python3
"""Bootstrap and test local GitLab, or return the P3 application to GitHub."""
import argparse
import base64
import json
from pathlib import Path
import re
import subprocess
import time

CONF = Path(__file__).resolve().parents[2] / "p3/confs"
PROJECT = "root/iot-playground"
REPO = f"http://gitlab.gitlab.svc.cluster.local/{PROJECT}.git"
APP = "playground-app"
BRANCH = "main"


def kubectl(*args, stdin=None):
    return subprocess.run(
        ["kubectl", "--context=k3d-mycluster", *args],
        input=stdin, stdout=subprocess.PIPE, text=True, check=True
    ).stdout.strip()


def inside(*args, stdin=None):
    return kubectl("-n", "gitlab", "exec", "-i", "deployment/gitlab", "--", *args, stdin=stdin)


def api(token, method, path, data=None, missing_ok=False):
    # Keep the short-lived token out of process arguments and disk files.
    config = f'header = "PRIVATE-TOKEN: {token}"\n'
    if data is not None:
        config += 'header = "Content-Type: application/json"\n'
        config += "data = " + json.dumps(json.dumps(data)) + "\n"
    result = inside("curl", "-sS", "--max-time", "60", "--config", "-",
                    "-X", method, "-w", "\\n%{http_code}",
                    "http://127.0.0.1/api/v4/" + path, stdin=config)
    body, _, code = result.rpartition("\n")
    if missing_ok and code == "404":
        return None
    if code == "204":
        return None
    if not code.startswith("2"):
        raise SystemExit(f"GitLab {method} {path} failed ({code}): {body[:250]}")
    return json.loads(body)


def seed(token, version):
    path = "projects/" + PROJECT.replace("/", "%2F")
    project = api(token, "GET", path, missing_ok=True)
    if project is None:
        project = api(token, "POST", "projects", {
            "name": "iot-playground", "visibility": "public", "default_branch": BRANCH
        })
    if project["path_with_namespace"] != PROJECT or project["visibility"] != "public":
        raise SystemExit("Expected a public local project at " + PROJECT)
    path = f"projects/{project['id']}/repository"
    actions = []
    # Preserve the same three resources Argo already tracks, including its
    # own Application. Its repoURL must also point to the local project.
    for name in ["deployment.yaml", "namespace-dev.yaml", "argocd-app.yaml"]:
        file = api(token, "GET", f"{path}/files/p3%2Fconfs%2F{name}?ref={BRANCH}", missing_ok=True)
        text = (CONF / name).read_text() if file is None else base64.b64decode(file["content"]).decode()
        original = text
        if name == "argocd-app.yaml":
            text = re.sub(r"(?m)^(\s*repoURL:).*", rf"\1 {REPO}", text)
        if name == "deployment.yaml" and version:
            text, count = re.subn(r"wil42/playground:v[12]\b", f"wil42/playground:{version}", text)
            if count != 1:
                raise SystemExit("Expected one playground image in the GitLab manifest")
        if file is None or text != original:
            action = {"action": "create" if file is None else "update",
                      "file_path": "p3/confs/" + name, "content": text}
            if file:
                action["last_commit_id"] = file["last_commit_id"]
            actions.append(action)
    if actions:
        api(token, "POST", path + "/commits", {
            "branch": BRANCH, "commit_message": "Deploy playground " + (version or "from P3"),
            "actions": actions
        })
    return api(token, "GET", path + "/branches/main")["commit"]["id"]


def local_revision(version):
    # Use the GitLab admin console just for initial authorization. Revoke
    # the API token even when creating or updating the project fails.
    token = inside("gitlab-rails", "runner", """
      user = User.find_by_username!('root')
      pat = user.personal_access_tokens.create!(name: 'iot-local-bootstrap',
        scopes: [:api], expires_at: Date.tomorrow)
      puts pat.token
    """).splitlines()[-1]
    try:
        return seed(token, version)
    finally:
        api(token, "DELETE", "personal_access_tokens/self")


def switch(source, revision, version):
    patch = {"spec": {"source": {"repoURL": source}},
             "metadata": {"annotations": {"argocd.argoproj.io/refresh": "hard"}}}
    kubectl("-n", "argocd", "patch", "application", APP, "--type=merge", "-p", json.dumps(patch))
    deadline = time.monotonic() + 300
    while time.monotonic() < deadline:
        status = json.loads(kubectl("-n", "argocd", "get", "application", APP, "-o", "json"))["status"]
        sync = status.get("sync", {})
        if (sync.get("comparedTo", {}).get("source", {}).get("repoURL") == source
                and (not revision or sync.get("revision") == revision)
                and sync.get("status") == "Synced" and status.get("health", {}).get("status") == "Healthy"):
            response = subprocess.run(["curl", "-fsS", "--max-time", "5",
                                       "http://127.0.0.1:8888/"], stdout=subprocess.PIPE, text=True)
            if response.returncode == 0 and (not version or json.loads(response.stdout)["message"] == version):
                print(source, sync["revision"][:10], "Synced Healthy", response.stdout.strip())
                return
        time.sleep(4)
    raise SystemExit(f"Argo CD did not reconcile {source} in 300s: {status.get('conditions', [])}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", choices=["github", "gitlab"])
    parser.add_argument("version", nargs="?", choices=["v1", "v2"])
    args = parser.parse_args()
    if args.source == "github":
        if args.version:
            parser.error("Change GitHub versions through git commit and push")
        manifest = (CONF / "argocd-app.yaml").read_text()
        switch(re.search(r"repoURL:\s*(\S+)", manifest).group(1), None, None)
    else:
        switch(REPO, local_revision(args.version), args.version)
