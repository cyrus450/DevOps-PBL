# Ansible-driven GitOps deployment

Release a web app by changing one image tag in Git. Start at **v1**, deploy **v2**, then revert the release commit to restore **v1**. Both versions display their release on the home page.

## How it works

| Component | What to show |
| --- | --- |
| Docker | `app/Dockerfile` bakes the version into the app image. |
| Ansible | `ansible/render.yml` fills the Jinja2 templates and writes YAML into `gitops/dev/`. |
| Git | The Deployment in `main` records the desired image tag. |
| Argo CD | The controller in the cluster reads Git and applies the committed manifests automatically. |
| Kubernetes | A Deployment runs two replicas. During a rollout it can start one extra Pod and waits for readiness before retiring an old one. A Service keeps the same address throughout. |

## Prepare once

Use macOS or Linux with Docker running, Git, Make, Python 3.11+, kind, kubectl and the GitHub CLI. On this Mac the project includes a local Python environment. On a fresh checkout run `make deps` to create it. Sign in with `gh auth login` using an account with access to the private project and permission to register a read-only deploy key.

From the repository root on the up-to-date `main` branch:

```sh
make setup
make verify VERSION=v1
```

Setup builds both demo images for the host architecture and loads them into a dedicated kind cluster, so the local rollout can use the images without registry credentials. It installs Argo CD, registers a repository-specific read-only key and configures the app to follow Git. Initial setup needs internet access and several GB of free disk space. The app listens at [localhost:8080](http://localhost:8080).

## Present the release

1. Open the app and show **Release v1**. In a second terminal run `make watch` to watch Pods.
2. Generate the v2 manifest and show the image tag change.

   ```sh
   make render VERSION=v2
   git diff -- gitops/dev
   ```

3. Commit and push. Save the release commit ID for the rollback.

   ```sh
   git add gitops/dev
   git commit -m "Deploy v2"
   release_commit=$(git rev-parse HEAD)
   git push origin main
   make verify VERSION=v2
   ```

   Refresh the page. Explain that Argo CD picked up the commit and Kubernetes replaced the Pods. Verification checks the Git revision, Argo CD sync and health, rollout completion, and the version returned by HTTP.

4. In the same shell, revert that commit and watch the app return to v1.

   ```sh
   git revert --no-edit "$release_commit"
   git push origin main
   make verify VERSION=v1
   make status
   ```

## Show Argo CD

Run `make ui` in another terminal. Open [the local Argo CD dashboard](https://localhost:8081) and accept the local demo certificate. Use the username `admin`. To display the generated password in your own terminal, run:

```sh
kubectl --context kind-release-demo -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d
```

## Rehearse on GitHub

Under **Actions → Rehearse release and rollback → Run workflow**, choose `main`. The job publishes the two Linux AMD64 images to GHCR and runs the same v1 → v2 → v1 sequence on a fresh kind cluster. Each run uses its own Git branch and leaves the release and revert commits there for inspection. The runner cluster lasts for the job. The local cluster stays available for the browser presentation.

## If the page hasn't changed

Run `make status`. Check whether Argo CD has synced the commit, whether both replicas are ready, and whether you pushed to the tracked branch. For more detail:

```sh
kubectl --context kind-release-demo -n argocd describe application release-demo
kubectl --context kind-release-demo -n demo describe deployment release-demo
```

To remove the local demo cluster after presenting, run `kind delete cluster --name release-demo`. The read-only deploy key is stored in the ignored `.demo/` directory. You can revoke it in the repository's **Settings → Deploy keys**.
