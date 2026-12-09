1. Run from the repository root (requires `kind` and `kubectl`):

command:
bash bootstrap.sh


2. the script creates the kind cluster from `cluster.yml`, taints the MySQL nodes and applies all manifests.


command
kubectl get nodes --show-labels


3. Expected: `kind-worker` and `kind-worker2` have `app=mysql`; `kind-worker3`, `kind-worker4` and `kind-worker5` have `app=todoapp`.


command:
kubectl describe nodes -l app=mysql | grep Taints


4. Expected: `app=mysql:NoSchedule` on both nodes labeled `app=mysql`.



command:
kubectl get pods -n mysql -o wide


5. Expected: 2 pods (`mysql-0`, `mysql-1`) in `Running` state, each on a different node labeled `app=mysql` (`kind-worker` and `kind-worker2`). This confirms the toleration, node affinity and pod anti-affinity rules.


command:
kubectl get pods -n todoapp -o wide


6. Expected: pods in `Running` state, each on a different node labeled `app=todoapp`. This confirms the preferred node affinity and the pod anti-affinity rule.