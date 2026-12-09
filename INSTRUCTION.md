# Controlling MySQL and ToDo Pod Scheduling

## Overview

Use taints, tolerations, Node Affinity, and Pod Anti-Affinity to place the Django ToDo application and MySQL on appropriate Kubernetes nodes.

| Resource | Manifest | Image | Scheduling configuration |
| --- | --- | --- | --- |
| StatefulSet `mysql`, namespace `mysql` | `.infrastructure/mysql/statefulSet.yml` | `mysql:8.0` | Two replicas; tolerate `app=mysql:NoSchedule`; require `app=mysql` nodes; separate MySQL Pods by hostname |
| Deployment `todoapp`, namespace `todoapp` | `.infrastructure/app/deployment.yml` | `ikulyk404/todoapp:4.0.1` | Prefer `app=todoapp` nodes with weight `100`; separate ToDo Pods by hostname |

`cluster.yml` defines one control-plane node and six workers: two with `app=mysql`, three with `app=todoapp`, and one without an `app` label.

Commands for inspecting nodes, labels, taints, and Pod placement follow `THEORY.md`, adapted to this project's context and namespaces. The taint JSONPath explicitly closes its range with `{end}`.

## Prepare and Deploy

Use your fork of the repository. Docker must be running; `kind`, `kubectl`, Bash, sufficient host resources, and network access for images and the remote ingress-nginx manifest are required. The port mappings in `cluster.yml` require available host ports `80`, `443`, `30007`, and `30008`.

Run all commands from the repository root containing `README.md`, `THEORY.md`, `cluster.yml`, `bootstrap.sh`, and `.infrastructure/`.

**Changes infrastructure:** deploy using the existing script:

```bash
bash bootstrap.sh
```

It creates cluster `kind` from `cluster.yml` if absent, selects `kind-kind`, waits for ready nodes, taints the MySQL workers, applies the MySQL/application resources, and installs/configures ingress-nginx. Existing clusters are reused without updating their configuration from `cluster.yml`.

The script uses the theory's cluster-creation and taint patterns, with project-specific values:

```bash
# Changes infrastructure; already performed by bootstrap.sh.
# These are explanatory extracts, not additional deployment steps.
kind create cluster --name kind --config cluster.yml --wait 120s
kubectl --context kind-kind taint nodes -l app=mysql app=mysql:NoSchedule --overwrite
```

The script selects MySQL nodes by the app=mysql label and applies
app=mysql:NoSchedule to every matching node. The --overwrite flag
allows an existing matching taint to be updated on subsequent runs.

The named workers must be the nodes labeled `app=mysql`. Inspect script output for failures: the current script does not stop automatically after every failed command, does not wait for ingress readiness, and repeating the taint command can report an existing taint. Do not delete the running cluster merely to validate scheduling.

## Validate Nodes, Labels, and Taints

**Purpose:** confirm the topology and MySQL node restrictions using the inspection commands from `THEORY.md`.

```bash
kubectl --context kind-kind get nodes -o wide
kubectl --context kind-kind get nodes --show-labels
kubectl --context kind-kind get nodes -o jsonpath='{range .items[*]}{.metadata.name} {.spec.taints[*]}{"\n"}{end}'
```

**Expected:** seven `Ready` nodes. `kind-worker` and `kind-worker2` have label `app=mysql` and taint `app=mysql:NoSchedule`. Workers 3–5 have `app=todoapp`; worker 6 has no `app` label. The control-plane's own `NoSchedule` taint is normal.

**If different:** missing labels or taints leave scheduling prerequisites incomplete. Unready or missing nodes mean the configured cluster is not fully available.

## Validate MySQL Scheduling

**Purpose:** inspect the live toleration and affinity, then verify actual placement.

```bash
kubectl --context kind-kind get statefulset mysql -n mysql -o 'jsonpath={.spec.template.spec.tolerations}{"\n"}{.spec.template.spec.affinity}{"\n"}'
kubectl --context kind-kind get statefulset -n mysql
kubectl --context kind-kind get pods -n mysql -o wide
```

**Expected:**

- Toleration: key `app`, operator `Equal`, value `mysql`, effect `NoSchedule`.
- Node Affinity: `requiredDuringSchedulingIgnoredDuringExecution` with `app In [mysql]`.
- Pod Anti-Affinity: `requiredDuringSchedulingIgnoredDuringExecution`, matching `app=mysql`, with topology key `kubernetes.io/hostname`.
- StatefulSet readiness `2/2`; `mysql-0` and `mysql-1` are `Running`, `1/1` ready, on different MySQL-labeled nodes.

**If different:** absent rules mean the live configuration does not satisfy the README. Wrong placement or unavailable replicas require investigation. Toleration permits tainted-node placement; required Node Affinity restricts the eligible nodes.

## Validate ToDo Scheduling

**Purpose:** confirm preferred Node Affinity and mandatory separation of application replicas.

```bash
kubectl --context kind-kind get deployment todoapp -n todoapp -o 'jsonpath={.spec.template.spec.affinity}{"\n"}'
kubectl --context kind-kind get deployment -n todoapp
kubectl --context kind-kind get pods -n todoapp -o wide
```

**Expected:** Node Affinity uses `preferredDuringSchedulingIgnoredDuringExecution`, `app In [todoapp]`, and integer weight `100`. Required Pod Anti-Affinity matches `app=todoapp` with topology key `kubernetes.io/hostname`. Ready/available replicas match the desired count, and ToDo Pods occupy different nodes.

**If different:** missing affinity or two ToDo replicas on the same node leave a requirement unmet. A ToDo Pod on `kind-worker6` is allowed: preferred affinity is not a mandatory restriction, even with weight `100`. The correctly spelled field is `preferredDuringSchedulingIgnoredDuringExecution`; the README's `Prefered...` spelling is a typo.

If a MySQL Pod is `Pending`, use the theory's `describe pod` pattern, restricted to events:

```bash
kubectl --context kind-kind describe pod mysql-0 -n mysql | sed -n '/^Events:/,$p'
```

**Purpose:** identify scheduling failures without printing the full Pod environment. **Expected:** after successful placement, no current scheduling failure blocks startup; old events may remain or expire. **If different:** `FailedScheduling` can identify untolerated taints, affinity mismatches, or insufficient resources. This diagnostic command was not executed during this document update.

## Check Services

**Purpose:** confirm supporting Services exist and the ToDo Service has backend addresses.

```bash
kubectl --context kind-kind get service mysql -n mysql
kubectl --context kind-kind get service -n todoapp
kubectl --context kind-kind get endpointslices -n todoapp -l kubernetes.io/service-name=todoapp-service
```

**Expected:** headless MySQL Service on port `3306`, `todoapp-service` on port `80` targeting application port `8080`, and EndpointSlice addresses corresponding to the ToDo Pods. `todoapp-nodeport` exposes NodePort `30007`.

**If different:** missing Services or backend addresses indicate incomplete deployment or selector/readiness problems. These checks establish supporting resource state, not HTTP functionality.

## Observed Verification Results

Read-only terminal checks on **9 December 2026**, context `kind-kind`, confirmed the following. This snapshot is actual observed data; earlier sections describe what future validation should show. Pod names and addresses can change after recreation.

| Node | Status | Application label | Relevant taint |
| --- | --- | --- | --- |
| `kind-control-plane` | Ready | None | `node-role.kubernetes.io/control-plane:NoSchedule` |
| `kind-worker` | Ready | `app=mysql` | `app=mysql:NoSchedule` |
| `kind-worker2` | Ready | `app=mysql` | `app=mysql:NoSchedule` |
| `kind-worker3` | Ready | `app=todoapp` | None |
| `kind-worker4` | Ready | `app=todoapp` | None |
| `kind-worker5` | Ready | `app=todoapp` | None |
| `kind-worker6` | Ready | None | None |

Selected columns from the observed Pod listings:

```text
NAMESPACE  NAME                       READY  STATUS   RESTARTS  NODE
mysql      mysql-0                    1/1    Running  0         kind-worker2
mysql      mysql-1                    1/1    Running  0         kind-worker
todoapp    todoapp-84b454bf85-f84np    1/1    Running  0         kind-worker4
todoapp    todoapp-84b454bf85-qk2td    1/1    Running  0         kind-worker6
```

MySQL StatefulSet and ToDo Deployment were both `2/2` ready. Live affinity/toleration rules matched the manifests. The MySQL and application Services existed; `todoapp-service` had backend addresses `10.244.2.3` and `10.244.7.4` on port `8080`.

The supporting HPA still reported unknown CPU and memory metrics. Autoscaling was not verified as functional and is not an additional scheduling requirement in this README. The local HPA manifest currently declares only CPU, while the live HPA listing still includes memory.

Deployment, restarts, deletion, HTTP checks, and a fresh-cluster run of `bootstrap.sh` were not performed during document preparation.

## Submit

Confirm every required label, taint, toleration, affinity rule, and placement check above. Include `INSTRUCTION.md` and the implementation in a pull request from your fork, then attach the PR URL on the learning platform. Fork ownership, PR creation, and platform submission are separate README requirements and were not verified by the cluster checks.
