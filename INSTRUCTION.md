# How to validate the changes

## 1. Create the cluster

```bash
kind create cluster --config cluster.yml
```

## 2. Check node labels and taints

```bash
kubectl get nodes -L app
kubectl get nodes -o custom-columns=NAME:.metadata.name,TAINTS:.spec.taints
```

Expected:
- 2 nodes labeled `app=mysql`
- 3 nodes labeled `app=todoapp`
- both `app=mysql` nodes are tainted with `app=mysql:NoSchedule`

## 3. Deploy everything

```bash
./bootstrap.sh
```

## 4. Check MySQL placement

```bash
kubectl get pods -n mysql -o wide
```

Expected:
- both `mysql-*` pods are `Running`
- they run only on the `app=mysql` nodes
- each pod is on a different node

## 5. Check ToDo app placement

```bash
kubectl get pods -n todoapp -o wide
```

Expected:
- `todoapp-*` pods run on `app=todoapp` nodes
- each pod is on a different node

## 6. Check that the taint keeps other pods away

No pods except MySQL (and system DaemonSets) should run on the `app=mysql` nodes:

```bash
kubectl get pods -A -o wide --field-selector spec.nodeName=<mysql-node-name>
```

## 7. Check the rules in the manifests (optional)

```bash
kubectl get statefulset mysql -n mysql -o jsonpath='{.spec.template.spec.tolerations}'
kubectl get statefulset mysql -n mysql -o jsonpath='{.spec.template.spec.affinity}'
kubectl get deployment todoapp -n todoapp -o jsonpath='{.spec.template.spec.affinity}'
```
