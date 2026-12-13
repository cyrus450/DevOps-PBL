#!/usr/bin/env bash
set -euo pipefail
cluster=release-demo
repo=cyrus450/DevOps-PBL
branch=${DEMO_BRANCH:-main}
k=(kubectl --context "kind-$cluster")

if ! kind get clusters | grep -Fxq "$cluster"; then
  kind create cluster --name "$cluster" --config infra/kind.yaml --wait 180s
fi
kind load docker-image --name "$cluster" ghcr.io/cyrus450/devops-pbl:{v1,v2}
"${k[@]}" create namespace argocd --dry-run=client -o yaml | "${k[@]}" apply -f -
"${k[@]}" apply --server-side -n argocd -f \
  https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.6/manifests/install.yaml
"${k[@]}" -n argocd patch configmap argocd-cm --type merge \
  -p '{"data":{"timeout.reconciliation":"15s","timeout.reconciliation.jitter":"0s"}}'
"${k[@]}" -n argocd rollout restart statefulset/argocd-application-controller
"${k[@]}" -n argocd rollout restart deployment/argocd-repo-server

if [[ -n "${DEMO_REPO_TOKEN:-}" ]]; then
  url="https://github.com/$repo.git"
  printf %s "$DEMO_REPO_TOKEN" | "${k[@]}" -n argocd create secret generic demo-repo \
    --from-literal=type=git --from-literal=url="$url" --from-literal=username=x-access-token \
    --from-file=password=/dev/stdin --dry-run=client -o yaml | "${k[@]}" apply --server-side -f -
else
  url="git@github.com:$repo.git"
  mkdir -p .demo
  if [[ ! -f .demo/repo-key ]]; then
    ssh-keygen -q -t ed25519 -N '' -C 'read-only release demo' -f .demo/repo-key
  fi
  public_key=$(cut -d ' ' -f 1,2 .demo/repo-key.pub)
  keys=$(gh api --paginate "repos/$repo/keys" --jq '.[].key')
  if ! grep -Fxq "$public_key" <<< "$keys"; then
    gh repo deploy-key add .demo/repo-key.pub --repo "$repo" --title "release-demo-$(hostname)"
  fi
  "${k[@]}" -n argocd create secret generic demo-repo --from-literal=type=git \
    --from-literal=url="$url" --from-file=sshPrivateKey=.demo/repo-key \
    --dry-run=client -o yaml | "${k[@]}" apply --server-side -f -
fi
"${k[@]}" -n argocd label secret demo-repo argocd.argoproj.io/secret-type=repository --overwrite
"${k[@]}" apply -f - <<YAML
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: release-demo
  namespace: argocd
spec:
  project: default
  source:
    repoURL: $url
    targetRevision: $branch
    path: gitops/dev
  destination:
    server: https://kubernetes.default.svc
    namespace: demo
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
      - CreateNamespace=true
YAML
