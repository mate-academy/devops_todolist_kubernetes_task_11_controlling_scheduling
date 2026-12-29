# Validation instructions

Run all commands from the root of the repository.

## 1. Create the cluster and deploy the project

```bash
kind create cluster --config cluster.yml
bash bootstrap.sh
```

Wait a few minutes until all pods are running.

## 2. Validate node labels

```bash
kubectl get nodes -L app
```

Expected result: 2 nodes have the label `app=mysql`, 3 nodes have the label `app=todoapp`.

## 3. Validate taints

```bash
kubectl describe nodes -l app=mysql | grep Taints
```

Expected result: the taint `app=mysql:NoSchedule` is shown for both MySQL nodes.

## 4. Validate MySQL scheduling

```bash
kubectl get pods -n mysql -o wide
```

Expected result:
- `mysql-0` and `mysql-1` are `Running`;
- both pods run on nodes with the label `app=mysql` (Node Affinity and Toleration);
- the pods run on different nodes (Pod Anti-Affinity).

## 5. Validate todoapp scheduling

```bash
kubectl get pods -n todoapp -o wide
```

Expected result:
- all `todoapp` pods are `Running`;
- the pods run on different nodes (Pod Anti-Affinity);
- the pods prefer nodes with the label `app=todoapp` (Node Affinity). This rule is preferred, so another node without a taint can be used if these nodes are not available.