#!/bin/bash

set -e

# Create cluster if not exists start
# Run this script from the project root.
kind_cluster_names="$(kind get clusters)"

if ! printf '%s\n' "$kind_cluster_names" | grep -Fxq 'kind'; then
    kind create cluster --name kind --config cluster.yml --wait 120s
fi

kubectl config use-context kind-kind
kubectl cluster-info
kubectl wait --for=condition=Ready nodes --all --timeout=120s
# Create cluster end

kubectl --context kind-kind taint nodes -l app=mysql app=mysql:NoSchedule --overwrite

kubectl apply -f .infrastructure/mysql/ns.yml
kubectl apply -f .infrastructure/mysql/configMap.yml
kubectl apply -f .infrastructure/mysql/secret.yml
kubectl apply -f .infrastructure/mysql/service.yml
kubectl apply -f .infrastructure/mysql/statefulSet.yml


kubectl apply -f .infrastructure/app/ns.yml
kubectl apply -f .infrastructure/app/pv.yml
kubectl apply -f .infrastructure/app/pvc.yml
kubectl apply -f .infrastructure/app/secret.yml
kubectl apply -f .infrastructure/app/configMap.yml
kubectl apply -f .infrastructure/app/clusterIp.yml
kubectl apply -f .infrastructure/app/nodeport.yml
kubectl apply -f .infrastructure/app/hpa.yml
kubectl apply -f .infrastructure/app/deployment.yml

# Install Ingress Controller
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml

kubectl rollout status deployment/ingress-nginx-controller \
  -n ingress-nginx --timeout=180s

kubectl patch deployment ingress-nginx-controller \
  -n ingress-nginx \
  --type=merge \
  -p '{"spec":{"template":{"spec":{"nodeSelector":{"kubernetes.io/os":"linux","ingress-ready":"true"}}}}}'

 kubectl apply -f .infrastructure/ingress/ingress.yml
