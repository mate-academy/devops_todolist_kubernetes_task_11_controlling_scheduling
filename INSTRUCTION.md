# Deployment Instructions

## Prerequisites

- [kind](https://kind.sigs.k8s.io/) installed
- [kubectl](https://kubernetes.io/docs/tasks/tools/) installed
- Docker running

## Deploy to Kubernetes

Run the bootstrap script:
```bash
bash bootstrap.sh
```

Or manually step by step:
```bash
kind create cluster --config cluster.yml

# Taint nodes labeled with app=mysql
kubectl taint nodes -l app=mysql app=mysql:NoSchedule

# MySQL namespace and resources
kubectl apply -f .infrastructure/mysql/ns.yml
kubectl apply -f .infrastructure/mysql/configMap.yml
kubectl apply -f .infrastructure/mysql/secret.yml
kubectl apply -f .infrastructure/mysql/service.yml
kubectl apply -f .infrastructure/mysql/statefulSet.yml

# Todoapp namespace and resources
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

kubectl wait --namespace ingress-nginx \
  --for=condition=ready pod \
  --selector=app.kubernetes.io/component=controller \
  --timeout=90s

kubectl apply -f .infrastructure/ingress/ingress.yml
```

## Validate Nodes

Check nodes have correct labels:
```bash
kubectl get nodes --show-labels
```

Expected: 2 nodes with `app=mysql`, 3 nodes with `app=todoapp`.

Check nodes have correct taints:
```bash
kubectl describe nodes -l app=mysql | grep Taints
```

Expected:
```
Taints: app=mysql:NoSchedule
```

## Validate MySQL StatefulSet

Check MySQL pods are running on tainted nodes:
```bash
kubectl get pods -n mysql -o wide
```

Expected: `mysql-0` and `mysql-1` running on different nodes with label `app=mysql`.

Verify each MySQL pod is on a node with `app=mysql` label:
```bash
kubectl get pod mysql-0 -n mysql -o jsonpath='{.spec.nodeName}' | xargs kubectl get node -o jsonpath='{.metadata.labels.app}'
kubectl get pod mysql-1 -n mysql -o jsonpath='{.spec.nodeName}' | xargs kubectl get node -o jsonpath='{.metadata.labels.app}'
```

Expected: `mysql` for both pods

## Validate Todoapp Deployment

Check todoapp pods are running on correct nodes:
```bash
kubectl get pods -n todoapp -o wide
```

Expected: todoapp pods running on nodes with label `app=todoapp`. Each replica must be on a **different** node — verify that the `NODE` column shows different node names for each pod (Pod Anti-Affinity requirement).

Verify affinity rules are applied:
```bash
kubectl describe pod -n todoapp | grep -A 10 "Affinity"
```

## Validate App is Accessible

Check Ingress:
```bash
kubectl get ingress -n todoapp
```

Expected:
```
NAME           CLASS   HOSTS   ADDRESS     PORTS   AGE
mate-ingress   nginx   *       localhost   80      <age>
```

Open in browser: http://localhost

Expected: ToDo app is running, no 404 errors in browser console.
