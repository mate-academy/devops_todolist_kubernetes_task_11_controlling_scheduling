# Controlling scheduling: labels, taints and affinity

## Prerequisites
Docker, `kind` and `kubectl` installed. The cluster has 7 nodes, so Docker needs enough memory (about 8 GB or more).

## Deploy
Run from the root of the repository (Linux, macOS, WSL or Git Bash):
```bash
bash bootstrap.sh
```
The script:
1. creates the kind cluster `todoapp` from `cluster.yml` (2 workers labeled `app=mysql`, 3 workers labeled `app=todoapp`, 1 worker without a label);
2. prints the node labels and taints;
3. taints the nodes labeled `app=mysql` with `app=mysql:NoSchedule`;
4. deploys MySQL and the application and installs the ingress controller.

## What was changed
- **StatefulSet** (`.infrastructure/mysql/statefulSet.yml`): a toleration for `app=mysql:NoSchedule`, a required node affinity for nodes labeled `app=mysql` and a required pod anti-affinity (`topologyKey: kubernetes.io/hostname`), so two MySQL pods never share a node.
- **Deployment** (`.infrastructure/app/deployment.yml`): a preferred node affinity (`preferredDuringSchedulingIgnoredDuringExecution`) for nodes labeled `app=todoapp` and a required pod anti-affinity, so two application pods never share a node. It runs 3 replicas.

## How to validate
1. Inspect labels:
   ```bash
   kubectl get nodes --show-labels
   ```
   Expected: two workers have `app=mysql`, three workers have `app=todoapp`.
2. Inspect taints:
   ```bash
   kubectl describe nodes | grep -E "^Name:|^Taints:"
   ```
   Expected: the two `app=mysql` workers have `app=mysql:NoSchedule`, the control-plane has its default taint, the other workers have `<none>`.
3. MySQL pods are scheduled on the tainted `app=mysql` nodes, one per node:
   ```bash
   kubectl get pods -n mysql -o wide
   ```
   Expected: `mysql-0` and `mysql-1` are `Running` and the NODE column shows the two different nodes labeled `app=mysql`.
4. Application pods are spread over different nodes and avoid the MySQL nodes:
   ```bash
   kubectl get pods -n todoapp -o wide
   ```
   Expected: the three pods are `Running` on three different nodes, preferably the ones labeled `app=todoapp`. None of them is on an `app=mysql` node because those nodes are tainted.
5. Pod anti-affinity really blocks scheduling (MySQL):
   ```bash
   kubectl scale statefulset mysql -n mysql --replicas=3
   kubectl get pods -n mysql
   kubectl describe pod mysql-2 -n mysql
   kubectl scale statefulset mysql -n mysql --replicas=2
   ```
   Expected: `mysql-2` stays `Pending`. The events say that no node matches the pod anti-affinity rules or the node affinity, because only two nodes are labeled `app=mysql`.

## Cleanup
```bash
kind delete cluster --name todoapp
```
