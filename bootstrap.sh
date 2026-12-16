
#!/bin/bash
set -euo pipefail

# Create Kind cluster
kind create cluster --config cluster.yml

# Wait until all nodes are Ready
kubectl wait --for=condition=Ready nodes --all --timeout=120s

# Inspect nodes and their labels
echo "=== Cluster nodes ==="
kubectl get nodes -o wide

echo "=== Node labels ==="
kubectl get nodes -L app

# Find nodes labeled app=mysql
mapfile -t mysql_nodes < <(
    kubectl get nodes -l app=mysql \
      -o custom-columns=NAME:.metadata.name --no-headers
)

# Ensure at least one MySQL node exists
if [[ ${#mysql_nodes[@]} -eq 0 ]]; then
    echo "ERROR: No nodes labeled app=mysql were found."
    echo "Check the node labels in cluster.yml."
    exit 1
fi

# Apply app=mysql:NoSchedule taint to MySQL nodes
echo "=== Tainting MySQL nodes ==="

for node in "${mysql_nodes[@]}"; do
    echo "Tainting node: $node"
    kubectl taint nodes "$node" app=mysql:NoSchedule --overwrite
done

# Verify node taints
echo "=== Node taints ==="
kubectl describe nodes

# Deploy MySQL infrastructure
kubectl apply -f .infrastructure/mysql/ns.yml
kubectl apply -f .infrastructure/mysql/configMap.yml
kubectl apply -f .infrastructure/mysql/secret.yml
kubectl apply -f .infrastructure/mysql/service.yml
kubectl apply -f .infrastructure/mysql/statefulSet.yml

# Deploy application infrastructure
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

# Apply Ingress resource
# kubectl apply -f .infrastructure/ingress/ingress.yml