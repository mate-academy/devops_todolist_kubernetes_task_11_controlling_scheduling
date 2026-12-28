# ToDo App Scheduling with Taints, Affinity and Anti-Affinity

## Prerequisites
- Kind installed
- `kubectl` configured

## Deploy

```bash
chmod +x bootstrap.sh
./bootstrap.sh

## Validate Node Labels and Taints

```bash
kubectl get nodes --show-labels
kubectl describe nodes | grep -A2 Taints

Expected:
- Two worker nodes have label `app=mysql` and taint `app=mysql:NoSchedule`.
- One worker node has label `app=todoapp`.

## Validate MySQL Scheduling

```bash
kubectl get pods -n mysql -o wide
```

Expected: MySQL pods (`mysql-0`, `mysql-1`, `mysql-2`) are scheduled on nodes with label `app=mysql`, each on a different node (anti-affinity).

Check that MySQL pods tolerate the taint:

```bash
kubectl describe pod -n mysql mysql-0 | grep -A3 Tolerations
```

## Validate ToDo App Scheduling

```bash
kubectl get pods -n mateapp -l app=todolist -o wide
```

Expected: ToDo pods prefer nodes with label `app=todoapp` and are spread across different nodes (preferred anti-affinity).

Check affinity rules:

```bash
kubectl describe pod -n mateapp <todoapp-pod> | grep -A10 Affinity
```

## Validate Application Access

```bash
curl -i http://localhost
```

Expected: HTTP `200 OK` with the ToDo app HTML.

## Troubleshooting

If a pod is `Pending`, check events:

```bash
kubectl describe pod -n mysql mysql-0
kubectl describe pod -n mateapp <todoapp-pod>
```

Common causes:
- Missing node labels (apply `kubectl label node ...`).
- Taint not tolerated (check `tolerations` in StatefulSet).
- Insufficient resources on nodes with required labels.
