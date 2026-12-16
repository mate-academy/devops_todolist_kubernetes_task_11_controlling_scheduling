# TodoApp and MySQL Scheduling — Validation Instructions

## 1. Objective

Validate the scheduling configuration of the TodoApp Deployment and MySQL StatefulSet.

The requirements are:

### TodoApp Deployment

1. **Node Affinity:** Prefer nodes labeled `app=todoapp` using `preferredDuringSchedulingIgnoredDuringExecution`.
2. **Pod Anti-Affinity:** Prevent TodoApp Pods from being scheduled on the same node using `requiredDuringSchedulingIgnoredDuringExecution`.

### MySQL StatefulSet

1. **Toleration:** Allow MySQL Pods to run on nodes tainted with `app=mysql:NoSchedule`.
2. **Node Affinity:** Require MySQL Pods to run on nodes labeled `app=mysql`.
3. **Pod Anti-Affinity:** Prevent MySQL Pods from being scheduled on the same node using `requiredDuringSchedulingIgnoredDuringExecution`.

All TodoApp commands assume the namespace is `todoapp`. MySQL commands assume the namespace is `mysql`.

## 2. Expected TodoApp Configuration

The Deployment should contain the following configuration under `spec.template.spec`:

```yaml
affinity:
  nodeAffinity:
    preferredDuringSchedulingIgnoredDuringExecution:
      - weight: 100
        preference:
          matchExpressions:
            - key: app
              operator: In
              values:
                - todoapp

  podAntiAffinity:
    requiredDuringSchedulingIgnoredDuringExecution:
      - labelSelector:
          matchExpressions:
            - key: app
              operator: In
              values:
                - todoapp
        topologyKey: kubernetes.io/hostname
```

### Important distinctions

| Configuration | Behavior |
|---|---|
| Preferred Node Affinity | Prefers nodes labeled `app=todoapp`. |
| Required Pod Anti-Affinity | Prevents matching Pods from sharing a node. |
| `weight: 100` | Maximum weight for this individual preference. |
| `topologyKey: kubernetes.io/hostname` | Applies anti-affinity at node level. |

**Remember:** Preferred affinity is a soft requirement. Required anti-affinity is a hard requirement.

## 3. Expected MySQL StatefulSet Configuration

The MySQL StatefulSet should contain the following configuration under `spec.template.spec`:

```yaml
tolerations:
  - key: app
    operator: Equal
    value: mysql
    effect: NoSchedule

affinity:
  nodeAffinity:
    requiredDuringSchedulingIgnoredDuringExecution:
      nodeSelectorTerms:
        - matchExpressions:
            - key: app
              operator: In
              values:
                - mysql

  podAntiAffinity:
    requiredDuringSchedulingIgnoredDuringExecution:
      - labelSelector:
          matchExpressions:
            - key: app
              operator: In
              values:
                - mysql
        topologyKey: kubernetes.io/hostname
```

### How these rules work together

| Configuration | Behavior |
|---|---|
| Toleration | Allows MySQL Pods onto nodes tainted with `app=mysql:NoSchedule`. |
| Required Node Affinity | Restricts MySQL Pods to nodes labeled `app=mysql`. |
| Required Pod Anti-Affinity | Prevents matching MySQL Pods from sharing a node. |

**Important:** A toleration does not force a Pod onto a node. Node affinity determines which nodes are eligible. Pod anti-affinity determines whether another matching MySQL Pod can already occupy the node.

## 4. Check Kubernetes Cluster and Nodes

Check the active Kubernetes context:

```bash
kubectl config current-context
```

List available nodes:

```bash
kubectl get nodes -o wide
```

Check node labels:

```bash
kubectl get nodes --show-labels
```

Check the application labels:

```bash
kubectl get nodes -L app
```

Your cluster should have nodes labeled appropriately:

```text
app=mysql
app=todoapp
```

Example:

```text
NAME                     STATUS   ROLES           APP
mysql-lab-control-plane  Ready    control-plane   <none>
mysql-lab-worker         Ready    <none>          mysql
mysql-lab-worker2        Ready    <none>          todoapp
mysql-lab-worker3        Ready    <none>          todoapp
```

Actual node names and labels depend on your Kind configuration.

## 5. Validate MySQL Node Labels and Taints

### 5.1 Check MySQL node labels

List nodes labeled `app=mysql`:

```bash
kubectl get nodes -l app=mysql
```

Verify the labels:

```bash
kubectl get nodes -L app
```

At least one node must have the label:

```text
app=mysql
```

If necessary, label a worker node:

```bash
kubectl label nodes <worker-node-name> app=mysql
```

### 5.2 Check the MySQL taint

Inspect the taints on all nodes:

```bash
kubectl describe nodes
```

Alternatively, inspect taints in a more compact format:

```bash
kubectl get nodes -o custom-columns='NODE:.metadata.name,TAINTS:.spec.taints'
```

The MySQL nodes should contain:

```text
app=mysql:NoSchedule
```

To inspect a specific MySQL node:

```bash
kubectl describe node <mysql-node-name>
```

Look for:

```text
Taints: app=mysql:NoSchedule
```

If the taint is missing, apply it:

```bash
kubectl taint nodes <mysql-node-name> app=mysql:NoSchedule
```

Verify again:

```bash
kubectl get nodes -o custom-columns='NODE:.metadata.name,TAINTS:.spec.taints'
```

**Important:** Nodes with the `app=mysql:NoSchedule` taint reject Pods that do not have a matching toleration.

## 6. Validate MySQL StatefulSet Configuration

List StatefulSets:

```bash
kubectl get statefulsets -n mysql
```

Inspect the StatefulSet:

```bash
kubectl describe statefulset <statefulset-name> -n mysql
```

Inspect its complete YAML:

```bash
kubectl get statefulset <statefulset-name> -n mysql -o yaml
```

Verify the following:

- Pod template labels include `app: mysql`.
- Toleration key is `app`.
- Toleration operator is `Equal`.
- Toleration value is `mysql`.
- Toleration effect is `NoSchedule`.
- Node affinity uses `requiredDuringSchedulingIgnoredDuringExecution`.
- Node affinity matches `app=mysql`.
- Pod anti-affinity uses `requiredDuringSchedulingIgnoredDuringExecution`.
- Pod anti-affinity matches `app=mysql`.
- Topology key is `kubernetes.io/hostname`.

### 6.1 Inspect MySQL tolerations

```bash
kubectl get statefulset <statefulset-name> -n mysql \
  -o jsonpath='{.spec.template.spec.tolerations}{"\n"}'
```

Expected configuration:

```yaml
- key: app
  operator: Equal
  value: mysql
  effect: NoSchedule
```

### 6.2 Inspect MySQL node affinity

```bash
kubectl get statefulset <statefulset-name> -n mysql \
  -o jsonpath='{.spec.template.spec.affinity.nodeAffinity}{"\n"}'
```

Verify that the configuration requires nodes labeled `app=mysql`.

### 6.3 Inspect MySQL pod anti-affinity

```bash
kubectl get statefulset <statefulset-name> -n mysql \
  -o jsonpath='{.spec.template.spec.affinity.podAntiAffinity}{"\n"}'
```

Verify that:

- The selector matches `app=mysql`.
- The rule uses `requiredDuringSchedulingIgnoredDuringExecution`.
- The topology key is `kubernetes.io/hostname`.

## 7. Validate MySQL Pod Scheduling

List MySQL Pods:

```bash
kubectl get pods -n mysql -o wide
```

Example:

```text
NAME       READY   STATUS    NODE
mysql-0    1/1     Running   mysql-lab-worker
mysql-1    1/1     Running   mysql-lab-worker2
```

Each MySQL Pod should run on a different node.

Inspect individual Pods:

```bash
kubectl describe pod <mysql-pod-name> -n mysql
```

Check the Events section if a Pod remains Pending.

Possible scheduling problems include:

- No nodes labeled `app=mysql`.
- Missing `app=mysql:NoSchedule` toleration.
- Missing node affinity.
- Another MySQL Pod already occupying the only eligible node due to required pod anti-affinity.
- Insufficient CPU or memory resources.

**Important:** If you have two MySQL replicas and use required pod anti-affinity, you need at least two eligible MySQL nodes.

## 8. Validate TodoApp Deployment Configuration

List Deployments:

```bash
kubectl get deployments -n todoapp
```

Inspect the Deployment:

```bash
kubectl describe deployment <deployment-name> -n todoapp
```

Inspect the full YAML:

```bash
kubectl get deployment <deployment-name> -n todoapp -o yaml
```

Verify the following:

- Pod template labels include `app: todoapp`.
- Node affinity uses `preferredDuringSchedulingIgnoredDuringExecution`.
- Node affinity matches `app=todoapp`.
- Pod anti-affinity uses `requiredDuringSchedulingIgnoredDuringExecution`.
- Pod anti-affinity matches `app=todoapp`.
- Topology key is `kubernetes.io/hostname`.

Inspect Pod template labels:

```bash
kubectl get deployment <deployment-name> -n todoapp \
  -o jsonpath='{.spec.template.metadata.labels}{"\n"}'
```

Inspect affinity:

```bash
kubectl get deployment <deployment-name> -n todoapp \
  -o jsonpath='{.spec.template.spec.affinity}{"\n"}'
```

## 9. Apply the Updated Deployment

Apply your manifest:

```bash
kubectl apply -f deployment.yml
```

Check rollout status:

```bash
kubectl rollout status deployment/<deployment-name> -n todoapp
```

Check Deployment status:

```bash
kubectl get deployments -n todoapp
```

The desired and available replica counts should match.

## 10. Validate TodoApp Pod Distribution

Execute:

```bash
kubectl get pods -n todoapp -l app=todoapp -o wide
```

Example:

```text
NAME                       READY   STATUS    NODE
todoapp-xxxxxxxxxx-aaaaa   1/1     Running   mysql-lab-worker2
todoapp-xxxxxxxxxx-bbbbb   1/1     Running   mysql-lab-worker3
```

Each TodoApp Pod must be running on a different node.

You can also use:

```bash
kubectl get pods -n todoapp -l app=todoapp \
  -o custom-columns='POD:.metadata.name,NODE:.spec.nodeName'
```

If two TodoApp Pods have the same node name, investigate the Pod labels and anti-affinity configuration.

## 11. Validate TodoApp Node Affinity

Check which nodes have the TodoApp label:

```bash
kubectl get nodes -l app=todoapp
```

Then inspect Pod placement:

```bash
kubectl get pods -n todoapp -l app=todoapp -o wide
```

Ideally, Pods should be scheduled on nodes labeled `app=todoapp`.

However, remember that you are using:

```yaml
preferredDuringSchedulingIgnoredDuringExecution
```

Kubernetes prefers matching nodes but can schedule Pods elsewhere if necessary.

Therefore, a Pod running on an unlabeled node does not automatically indicate a configuration failure.

### Testing a new scheduling decision

Changing a node label does not automatically move existing Pods.

To trigger new scheduling decisions in your lab, restart the Deployment:

```bash
kubectl rollout restart deployment/<deployment-name> -n todoapp
```

Wait for the rollout:

```bash
kubectl rollout status deployment/<deployment-name> -n todoapp
```

Inspect placement again:

```bash
kubectl get pods -n todoapp -l app=todoapp -o wide
```

A restart creates a new scheduling opportunity, but does not guarantee placement on a preferred node.

## 12. Test TodoApp Pod Anti-Affinity

Let's deliberately test whether Kubernetes prevents TodoApp Pods from sharing a node.

Suppose your Deployment has two replicas and two eligible worker nodes.

Temporarily increase the replica count to three:

```bash
kubectl scale deployment/<deployment-name> -n todoapp --replicas=3
```

Check:

```bash
kubectl get pods -n todoapp -l app=todoapp -o wide
```

Expected behavior:

- First Pod runs on Worker 1.
- Second Pod runs on Worker 2.
- Third Pod remains Pending because neither worker can accept another matching TodoApp Pod.

Inspect the Pending Pod:

```bash
kubectl describe pod <pending-pod-name> -n todoapp
```

Look at the Events section.

You should find a scheduling message indicating that nodes did not satisfy the Pod anti-affinity requirements.

Restore the original replica count:

```bash
kubectl scale deployment/<deployment-name> -n todoapp --replicas=2
```

Check again:

```bash
kubectl get pods -n todoapp -l app=todoapp -o wide
```

**Important:** This test assumes other scheduling requirements, such as CPU, memory, node readiness, and taints, are satisfied.
