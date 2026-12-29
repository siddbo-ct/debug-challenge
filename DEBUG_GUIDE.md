# Kubernetes Real-Time Troubleshooting Guide

When troubleshooting an unfamiliar Kubernetes incident without knowing the root cause upfront, follow a **top-down diagnostic funnel** across four layers: **Cluster & Scheduling -> Pod & Container -> RBAC & Identity -> Networking**.

---

## Phase 1: Bird's-Eye Overview (First 30 Seconds)

Map out all workloads, storage, network policies, and recent events in the target namespace before inspecting individual objects:

```bash
# 1. Inspect workloads, pods, services, PVCs, and network policies together
kubectl get all,pvc,netpol -n <namespace> -o wide

# 2. Check chronological cluster warning events
kubectl get events -n <namespace> --sort-by='.lastTimestamp'
```

---

## Phase 2: Pod Lifecycle & Scheduling Triage

Identify the `STATUS` and `READY` columns from Phase 1 and follow the matching diagnostic path:

| Pod State | Root Cause Area | Key Diagnostic Commands |
| :--- | :--- | :--- |
| **`Pending`** | Scheduler cannot place the Pod (node taints, nodeSelectors, insufficient CPU/RAM, or unbound PVC). | `kubectl describe pod <pod> -n <ns>` (check **Events**)<br>`kubectl describe nodes` (check **Taints** & **Allocated resources**)<br>`kubectl get pvc,pv -n <ns>` |
| **`CreateContainerConfigError`** / **`ErrImagePull`** | Pod scheduled, but Kubelet cannot build or pull the container (missing Secret/ConfigMap key, bad image tag). | `kubectl describe pod <pod> -n <ns>` (check **Events**)<br>`kubectl get secret,cm -n <ns>` |
| **`CrashLoopBackOff`** / **`Error`** | Container starts and exits immediately (app error, wrong command, or `OOMKilled` Exit Code `137`). | `kubectl logs <pod> -n <ns> --previous`<br>`kubectl describe pod <pod> -n <ns>` (check **Last State -> Reason & Exit Code**) |
| **`Running` (`0/1` Ready)** | Container process is alive, but `readinessProbe` is failing. | `kubectl describe pod <pod> -n <ns>` (check **Readiness probe failed**)<br>Verify probe port, path, and file permissions inside the container |

### Common Deep-Dive Checks
* **Check for `OOMKilled` (Exit Code 137):**
  ```bash
  kubectl get pod <pod> -n <ns> -o jsonpath='{.status.containerStatuses[*].lastState.terminated}'
  ```
* **Verify Secret / ConfigMap Keys:**
  ```bash
  kubectl get secret <secret-name> -n <ns> -o jsonpath='{.data}'
  ```
* **Inspect Node Taints:**
  ```bash
  kubectl get nodes -o custom-columns=NAME:.metadata.name,TAINTS:.spec.taints
  ```

---

## Phase 3: Identity & RBAC Verification

If application logs show `403 Forbidden` or `cannot list resource` errors when interacting with the Kubernetes API:

```bash
# 1. Identify which ServiceAccount the Pod uses
kubectl get pod <pod> -n <ns> -o jsonpath='{.spec.serviceAccountName}'

# 2. Test permissions directly using 'kubectl auth can-i'
kubectl auth can-i <verb> <resource> -n <ns> --as=system:serviceaccount:<ns>:<sa-name>

# 3. Inspect attached Roles and RoleBindings
kubectl get role,rolebinding -n <ns>
kubectl describe role <role-name> -n <ns>
```

---

## Phase 4: Networking & Traffic Routing

Once all pods are `Running` and `1/1` Ready, trace traffic from client to destination:

### 1. Check Service Endpoints
```bash
kubectl get endpoints <service-name> -n <ns>
```
* If `ENDPOINTS` shows `<none>`, compare the Service selector with actual Pod labels:
  ```bash
  kubectl get svc <service-name> -n <ns> -o jsonpath='{.spec.selector}'
  kubectl get pods -n <ns> --show-labels
  ```

### 2. Inspect NetworkPolicies
```bash
kubectl get networkpolicy -n <ns>
kubectl describe networkpolicy <policy-name> -n <ns>
```
* Verify whether `Ingress` or `Egress` rules allow traffic from the source Pod's labels and namespace on the target port.

### 3. Test Live In-Cluster Connectivity
```bash
# Test from an existing client pod
kubectl exec -n <ns> <client-pod> -- curl -v --max-time 3 http://<service-name>:<port>

# Or spin up a temporary curl pod
kubectl run tmp-curl --image=curlimages/curl:8.5.0 -n <ns> --rm -it --restart=Never -- curl -v --max-time 3 http://<service-name>:<port>
```

---

## Quick Incident Checklist (The 4-Layer Rule)

1. **Scheduling & Storage:** Are nodes `Ready` and untainted (or tolerated)? Are CPU/Memory requests realistic? Are PVCs `Bound`?
2. **Container & Health:** Do Secret/ConfigMap keys match? Is memory high enough to avoid `OOMKilled`? Does `readinessProbe` match the app's port and path?
3. **RBAC:** Does the Pod's `ServiceAccount` have a `RoleBinding` granting the required `verbs` and `resources`?
4. **Network:** Does the `Service` have active `Endpoints`? Does a `NetworkPolicy` allow the traffic?
