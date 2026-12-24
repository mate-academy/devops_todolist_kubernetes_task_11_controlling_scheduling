#!/bin/bash
set -e

# 1. Cluster (nodes and their labels come from cluster.yml)
if ! kind get clusters | grep -q '^todoapp$'; then
  kind create cluster --name todoapp --config ./cluster.yml
fi
kubectl config use-context kind-todoapp

# 2. Inspect nodes: labels and taints
kubectl get nodes --show-labels
kubectl describe nodes | grep -E "^Name:|^Taints:"

# 3. Taint the nodes labeled app=mysql
kubectl taint nodes -l app=mysql app=mysql:NoSchedule --overwrite

# 4. MySQL
kubectl apply -f ./.infrastructure/mysql/ns.yml
kubectl apply -f ./.infrastructure/mysql/configMap.yml
kubectl apply -f ./.infrastructure/mysql/secret.yml
kubectl apply -f ./.infrastructure/mysql/service.yml
kubectl apply -f ./.infrastructure/mysql/statefulSet.yml
kubectl rollout status statefulset/mysql -n mysql --timeout=600s

# 5. Application
kubectl apply -f ./.infrastructure/app/ns.yml
kubectl apply -f ./.infrastructure/app/pv.yml
kubectl apply -f ./.infrastructure/app/pvc.yml
kubectl apply -f ./.infrastructure/app/secret.yml
kubectl apply -f ./.infrastructure/app/configMap.yml
kubectl apply -f ./.infrastructure/app/clusterIp.yml
kubectl apply -f ./.infrastructure/app/nodeport.yml
kubectl apply -f ./.infrastructure/app/hpa.yml
kubectl apply -f ./.infrastructure/app/deployment.yml
kubectl rollout status deployment/todoapp -n todoapp --timeout=300s

# 6. Install Ingress Controller
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.11.2/deploy/static/provider/kind/deploy.yaml
# kubectl apply -f ./.infrastructure/ingress/ingress.yml
