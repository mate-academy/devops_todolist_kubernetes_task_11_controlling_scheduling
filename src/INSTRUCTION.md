Run all commands from the repository root.

## 1. Create the Kubernetes cluster
```
kind create cluster --config cluster.yml
```

## 2. Inspect Nodes and Labels
```
kubectl get nodes
kubectl get nodes --show-labels
```
Verify that two worker nodes have the `app=mysql`
label and three worker nodes have the `app=todoapp`
label.

## 3. Deploy Kubernetes resources
```
bash bootstrap.sh
```
The script applies the MySQL node taints and deploys
all required Kubernetes resources.

## 4. Verify MySQL node taints
```
kubectl describe nodes -l app=mysql
```
Verify that both MySQL nodes have the following taint:
`app=mysql:NoSchedule`

## 5. Verify MySQL StatefulSet
```
kubectl get statefulset -n mysql
kubectl get pods -n mysql -o wide
kubectl get statefulset mysql -n mysql -o yaml
kubectl get deployment todoapp -n todoapp -o yaml
```

Expected results:

- MySQL pods run only on nodes labeled `app=mysql`.
- MySQL pods have the `app=mysql:NoSchedule` toleration.
- MySQL replicas are scheduled on different nodes.
- 
## 6. Verify ToDo application Deployment
```
kubectl get deployments -n todoapp
kubectl get pods -n todoapp -o wide
```
Expected results:
- Node Affinity prefers nodes labeled `app=todoapp`.
- This preference is not mandatory. Pods may be
  scheduled on other eligible nodes.
- Application replicas are scheduled on different nodes.

## 7. Verify all Kubernetes resources
```
kubectl get pods -A -o wide
```
Compare the NODE column for MySQL and ToDo replicas
within each application.
Replicas covered by required Pod Anti-Affinity must
run on different nodes. If there are not enough
eligible nodes, additional replicas remain Pending.