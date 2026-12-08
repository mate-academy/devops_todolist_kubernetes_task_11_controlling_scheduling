#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

CLUSTER_NAME="${CLUSTER_NAME:-todoapp-scheduling}"
CLUSTER_CONFIG="${CLUSTER_CONFIG:-cluster.yml}"
CONTEXT="kind-${CLUSTER_NAME}"

for command in docker kind kubectl; do
  command -v "$command" >/dev/null || { echo "Missing command: $command" >&2; exit 1; }
done
docker info >/dev/null

clusters="$(kind get clusters)"
if ! grep -Fxq "$CLUSTER_NAME" <<< "$clusters"; then
  kind create cluster --name "$CLUSTER_NAME" --config "$CLUSTER_CONFIG" --wait 180s
fi

# Always target this cluster, including when reusing it on a subsequent run.
k() { kubectl --context "$CONTEXT" "$@"; }
k wait --for=condition=Ready nodes --all --timeout=180s
k get nodes --show-labels
k get nodes -o custom-columns='NAME:.metadata.name,TAINTS:.spec.taints'

# Refuse an existing cluster that was created with a different topology.
for label in mysql todoapp; do
  if [[ -z "$(k get nodes -l "app=$label" -o name)" ]]; then
    echo "No app=$label nodes in $CONTEXT; create it using $CLUSTER_CONFIG." >&2
    exit 1
  fi
done
k taint nodes -l app=mysql app=mysql:NoSchedule --overwrite

k apply -f .infrastructure/mysql/ns.yml -f .infrastructure/app/ns.yml
k apply -f .infrastructure/mysql/
k rollout status statefulset/mysql -n mysql --timeout=300s

# Supply resource metrics for the existing HPA. The TLS override is for kind's
# self-signed kubelet certificates and must not be used in production.
k apply -f https://github.com/kubernetes-sigs/metrics-server/releases/download/v0.7.2/components.yaml
k patch deployment metrics-server -n kube-system --type=json \
  -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
k rollout status deployment/metrics-server -n kube-system --timeout=180s

k apply -f .infrastructure/app/
k rollout status deployment/todoapp -n todoapp --timeout=300s

# Pin the kind ingress controller manifests for reproducible bootstrap runs.
k apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.12.1/deploy/static/provider/kind/deploy.yaml
k rollout status deployment/ingress-nginx-controller -n ingress-nginx --timeout=300s
k wait --for=condition=complete job/ingress-nginx-admission-create \
  job/ingress-nginx-admission-patch -n ingress-nginx --timeout=180s
k apply -f .infrastructure/ingress/ingress.yml

k get pods -n mysql -o wide
k get pods -n todoapp -o wide
