# TodoApp Deployment — Scheduling Validation Instructions

## 1. Objective

Validate the scheduling configuration of the TodoApp Deployment.

The requirements are:

1. **Node Affinity:** Prefer nodes labeled `app=todoapp` using `preferredDuringSchedulingIgnoredDuringExecution`.
2. **Pod Anti-Affinity:** Prevent TodoApp Pods from being scheduled on the same node using `requiredDuringSchedulingIgnoredDuringExecution`.

All commands assume the Kubernetes namespace is `todoapp`.

## 2. Expected Configuration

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

## 3. Check Kubernetes Cluster and Nodes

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

At least one node should have the label:

```text
app=todoapp
```

If you haven't labeled a worker node:

```bash
kubectl label nodes <worker-node-name> app=todoapp
```

Verify:

```bash
kubectl get nodes -L app
```

Example:

```text
NAME                  STATUS   ROLES           APP
mysql-lab-control-plane Ready   control-plane   <none>
mysql-lab-worker       Ready    <none>          todoapp
mysql-lab-worker2      Ready    <none>          todoapp
```

Actual node names depend on your Kind configuration.

## 4. Validate Deployment Configuration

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

## 5. Apply the Updated Deployment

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

## 6. Validate Pod Distribution

This is one of the most important validation steps.

Execute:

```bash
kubectl get pods -n todoapp -l app=todoapp -o wide
```

Example:

```text
NAME                       READY   STATUS    NODE
todoapp-xxxxxxxxxx-aaaaa   1/1     Running   mysql-lab-worker
todoapp-xxxxxxxxxx-bbbbb   1/1     Running   mysql-lab-worker2
```

**What are you checking?**

Each TodoApp Pod must be running on a different node.

You can also use:

```bash
kubectl get pods -n todoapp -l app=todoapp \
  -o custom-columns='POD:.metadata.name,NODE:.spec.nodeName'
```

If two TodoApp Pods have the same node name, investigate the Pod labels and anti-affinity configuration.

## 7. Validate Node Affinity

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

## 8. Test Pod Anti-Affinity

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
