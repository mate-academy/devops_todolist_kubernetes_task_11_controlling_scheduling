# Deploy and validate scheduling

## Prerequisites and bootstrap

Install Docker, kind, and a kubectl version compatible with your cluster. Start
Docker and allow enough CPU and memory for seven kind nodes, two MySQL pods
(each requesting 1 GiB RAM and 500m CPU), the app, and cluster add-ons. A Docker
VM limited to 4 GiB and already running another cluster is insufficient for a
reliable full rollout. Internet access is needed to download images and the
pinned ingress-nginx and metrics-server manifests.

Ports 80, 443, 30007, and 30008 must be free. If another cluster uses them, copy
`cluster.yml`, change only `hostPort` values, and pass the copy via
`CLUSTER_CONFIG`. Do not delete another exercise's cluster to free ports.

From the repository root:

```bash
./bootstrap.sh
```

The script creates `todoapp-scheduling` from `cluster.yml` if absent, checks node
readiness and labels, prints existing taints, taints MySQL nodes, and deploys all
local resources plus the metrics server and ingress controller. It waits for
workloads before proceeding and exits on errors. It can be rerun; it reuses the
named cluster and explicitly targets its context for every kubectl command.
Existing clusters must already have the topology from `cluster.yml`; the script
does not retrofit node labels or mounts. Reapplying the Deployment resets its
replica count to two until the HPA reconciles it.

You can choose a different cluster name or configuration:

```bash
CLUSTER_NAME=scheduling-demo CLUSTER_CONFIG=cluster.yml ./bootstrap.sh
```

For the commands below, set the same name you used for bootstrap:

```bash
export CLUSTER_NAME=todoapp-scheduling
export CONTEXT="kind-${CLUSTER_NAME}"
```

The credentials in the repository are demonstration credentials. The
metrics-server `--kubelet-insecure-tls` option accommodates kind's self-signed
kubelet certificates; use this setup only for the local exercise.

## Check labels, taints, and placement

```bash
kubectl --context "$CONTEXT" get nodes --show-labels
kubectl --context "$CONTEXT" get nodes -l app=mysql -o custom-columns='NAME:.metadata.name,TAINTS:.spec.taints'
kubectl --context "$CONTEXT" get nodes -l app=todoapp
kubectl --context "$CONTEXT" get pods -n mysql -l app=mysql -o wide
kubectl --context "$CONTEXT" get pods -n todoapp -l app=todoapp -o wide
kubectl --context "$CONTEXT" get pvc -n mysql
kubectl --context "$CONTEXT" get pvc -n todoapp
```

Expected results:

- There are two `app=mysql` workers, three `app=todoapp` workers, one unlabeled
  worker, and one control-plane node. The control plane retains its default taint.
- Both MySQL workers have `app=mysql:NoSchedule`. Each MySQL pod tolerates exactly
  that taint and requires the `app=mysql` label. The two pods occupy different
  nodes because required pod anti-affinity uses `kubernetes.io/hostname`.
- The initial two ToDo pods occupy different workers. Their node affinity
  prefers `app=todoapp` with weight 100. Required pod anti-affinity prevents two
  ToDo pods from sharing a node. They do not tolerate the MySQL taint.
- PVCs are Bound once their pods have been scheduled.

Inspect the actual rules and rollout status:

```bash
kubectl --context "$CONTEXT" get statefulset mysql -n mysql -o yaml
kubectl --context "$CONTEXT" get deployment todoapp -n todoapp -o yaml
kubectl --context "$CONTEXT" rollout status statefulset/mysql -n mysql --timeout=300s
kubectl --context "$CONTEXT" rollout status deployment/todoapp -n todoapp --timeout=300s
kubectl --context "$CONTEXT" top nodes
kubectl --context "$CONTEXT" get hpa -n todoapp
```

The HPA can change the app replica count between two and five. Allow time for
metrics to appear. With strict anti-affinity, only four workers are eligible for
ToDo pods (three preferred and one fallback); a fifth replica must stay Pending.
Node affinity is a preference, so fallback placement is allowed. Resource
pressure can also cause fallback placement or Pending pods.

## Prove the scheduling constraints

Run these checks on this disposable exercise cluster after a successful
bootstrap. No scheduling test below should be run against another cluster.

First, request a third MySQL replica:

```bash
kubectl --context "$CONTEXT" scale statefulset/mysql -n mysql --replicas=3
kubectl --context "$CONTEXT" get pods -n mysql -w
# After mysql-2 appears as Pending, stop watching with Ctrl-C.
kubectl --context "$CONTEXT" describe pod mysql-2 -n mysql
```

`mysql-2` should remain Pending: there are only two correctly labeled nodes and
both already host a MySQL pod. Its FailedScheduling events should mention
anti-affinity and node affinity/selector mismatches (and possibly taints on
other nodes). The scheduler must not place it alongside either existing pod or
on a ToDo worker. Restore the StatefulSet:

```bash
kubectl --context "$CONTEXT" scale statefulset/mysql -n mysql --replicas=2
```

The extra `data-mysql-2` PVC may remain after scaling down. Kubernetes retains
StatefulSet claims by default; the cleanup section removes them with the cluster.
The two MySQL instances in this exercise are independent databases, not a
replicated MySQL service. The app connects to `mysql-0` through its stable DNS name.

Temporarily remove the HPA so it cannot override manual app scaling:

```bash
kubectl --context "$CONTEXT" delete hpa todoapp -n todoapp
kubectl --context "$CONTEXT" scale deployment/todoapp -n todoapp --replicas=4
kubectl --context "$CONTEXT" rollout status deployment/todoapp -n todoapp --timeout=300s
kubectl --context "$CONTEXT" get pods -n todoapp -l app=todoapp -o wide
```

With sufficient resources, four pods occupy four different nodes. One must use
the unlabeled worker, demonstrating that the app's node affinity is preferred.
Now request a fifth:

```bash
kubectl --context "$CONTEXT" scale deployment/todoapp -n todoapp --replicas=5
kubectl --context "$CONTEXT" get pods -n todoapp -l app=todoapp -w
# Stop watching with Ctrl-C once the additional pod is Pending.
kubectl --context "$CONTEXT" describe pods -n todoapp -l app=todoapp
```

FailedScheduling events for the Pending pod should identify anti-affinity and
untolerated taints. No eligible node can host a second ToDo pod. Restore the app
and HPA even if a test fails:

```bash
kubectl --context "$CONTEXT" scale deployment/todoapp -n todoapp --replicas=2
kubectl --context "$CONTEXT" apply -f .infrastructure/app/hpa.yml
```

## Check the application

With the default host ports:

```bash
curl --fail http://localhost:30007/api/health
curl --fail http://localhost:30007/api/ready
curl --fail http://localhost/api/health
```

Expect `Health OK`, `Readiness OK`, and `Health OK` respectively. Readiness takes
at least 30 seconds after app startup. Open `http://localhost:30007/` or
`http://localhost/` to register an account and create a ToDo item. For custom host
ports, substitute the configured mappings. Alternatively, forward the service:

```bash
kubectl --context "$CONTEXT" port-forward -n todoapp service/todoapp-service 8080:80
# In a second terminal:
curl --fail http://localhost:8080/api/health
```

If startup fails, inspect events and logs:

```bash
kubectl --context "$CONTEXT" get events -n mysql --sort-by=.lastTimestamp
kubectl --context "$CONTEXT" get events -n todoapp --sort-by=.lastTimestamp
kubectl --context "$CONTEXT" logs mysql-0 -n mysql
kubectl --context "$CONTEXT" logs -n todoapp -l app=todoapp --all-containers --tail=100
```

## Cleanup

Delete only the cluster created for this exercise when you no longer need its
data. This also deletes its local database volumes:

```bash
kind delete cluster --name "$CLUSTER_NAME"
```
