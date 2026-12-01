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
```

## 6. Verify ToDo application Deployment
```
kubectl get deployments -n todoapp
kubectl get pods -n todoapp -o wide
```


## 7. Verify all Kubernetes resources
```
kubectl get pods -A -o wide
```
Check that all required application and database
pods are running and that the scheduling rules
are working as expected.
