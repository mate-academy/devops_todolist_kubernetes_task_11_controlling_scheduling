#!/bin/bash

set -e

echo "Creating Kind cluster..."
kind create cluster --config cluster.yml --name todoapp-cluster

echo "Labeling worker nodes..."
kubectl label node todoapp-cluster-worker app=mysql --overwrite
kubectl label node todoapp-cluster-worker2 app=mysql --overwrite
kubectl label node todoapp-cluster-worker3 app=mysql --overwrite

kubectl label node todoapp-cluster-worker4 app=todoapp --overwrite
kubectl label node todoapp-cluster-worker5 app=todoapp --overwrite
kubectl label node todoapp-cluster-worker6 app=todoapp --overwrite

echo "Tainting mysql nodes..."
kubectl taint nodes -l app=mysql app=mysql:NoSchedule --overwrite

echo "Installing ingress-nginx controller..."
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml

echo "Waiting for ingress-nginx to be ready..."
kubectl wait --namespace ingress-nginx \
  --for=condition=ready pod \
  --selector=app.kubernetes.io/component=controller \
  --timeout=180s

echo "Applying MySQL namespace..."
kubectl apply -f .infrastructure/namespace.yml

echo "Applying MySQL resources..."
kubectl apply -f .infrastructure/secret.yml
kubectl apply -f .infrastructure/configmap-init.yml
kubectl apply -f .infrastructure/headless-service.yml
kubectl apply -f .infrastructure/statefulSet.yml

echo "Waiting for MySQL pods..."
kubectl wait --for=condition=Ready pod/mysql-0 -n mysql --timeout=180s

echo "Applying ToDo app namespace..."
kubectl create namespace mateapp --dry-run=client -o yaml | kubectl apply -f -

echo "Applying ToDo app resources..."
kubectl apply -f .infrastructure/configMap.yml
kubectl apply -f .infrastructure/secret.yml
kubectl apply -f .infrastructure/secret-app.yml
kubectl apply -f .infrastructure/pv.yml
kubectl apply -f .infrastructure/pvc.yml
kubectl apply -f .infrastructure/deployment.yml
kubectl apply -f .infrastructure/hpa.yml

echo "Applying Ingress..."
kubectl apply -f .infrastructure/ingress/ingress.yml

echo "Waiting for ToDo app..."
kubectl wait --for=condition=Available deployment/todoapp -n mateapp --timeout=120s

echo "Deployment complete."
