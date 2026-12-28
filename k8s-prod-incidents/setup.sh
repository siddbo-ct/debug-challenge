#!/bin/bash

# Wait until node01 is registered before tainting it
until kubectl get node node01 &>/dev/null; do
  sleep 2
done

# ISSUE 1: Worker node is tainted for dedicated workloads, blocking standard pods from scheduling
kubectl taint nodes node01 workload=critical:NoSchedule --overwrite

cat << 'EOF' | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: prod-incidents
---
# Secret holds 'DB_PASSWORD', but Deployment expects 'DATABASE_PASSWORD'
apiVersion: v1
kind: Secret
metadata:
  name: app-db-secret
  namespace: prod-incidents
type: Opaque
stringData:
  DB_PASSWORD: "SuperSecretPassword123!"
---
# ISSUE 1 & 2: Payment worker cannot schedule due to node01 taint,
# and once scheduled, fails with CreateContainerConfigError due to wrong Secret key name
apiVersion: apps/v1
kind: Deployment
metadata:
  name: payment-worker
  namespace: prod-incidents
spec:
  replicas: 1
  selector:
    matchLabels:
      app: payment-worker
  template:
    metadata:
      labels:
        app: payment-worker
    spec:
      containers:
        - name: worker
          image: busybox:1.36
          command: ["sh", "-c", "echo Connected with $APP_SECRET && sleep 3600"]
          env:
            - name: APP_SECRET
              valueFrom:
                secretKeyRef:
                  name: app-db-secret
                  key: DATABASE_PASSWORD
---
# ISSUE 3: Memory-intensive cache-warmer gets OOMKilled (Exit Code 137) due to 16Mi limit
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cache-warmer
  namespace: prod-incidents
spec:
  replicas: 1
  selector:
    matchLabels:
      app: cache-warmer
  template:
    metadata:
      labels:
        app: cache-warmer
    spec:
      tolerations:
        - key: "workload"
          operator: "Equal"
          value: "critical"
          effect: "NoSchedule"
      containers:
        - name: warmer
          image: python:3.11-alpine
          command: ["python3", "-c", "data = 'x' * (45 * 1024 * 1024); import time; time.sleep(3600)"]
          resources:
            requests:
              memory: "16Mi"
            limits:
              memory: "16Mi"
---
# ISSUE 4: Pod watcher uses ServiceAccount 'pod-auditor', which lacks 'list' permission on pods
apiVersion: v1
kind: ServiceAccount
metadata:
  name: pod-auditor
  namespace: prod-incidents
---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: pod-reader-role
  namespace: prod-incidents
rules:
  - apiGroups: [""]
    resources: ["configmaps"]
    verbs: ["get", "list"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: read-pods-binding
  namespace: prod-incidents
subjects:
  - kind: ServiceAccount
    name: pod-auditor
    namespace: prod-incidents
roleRef:
  kind: Role
  name: pod-reader-role
  apiGroup: rbac.authorization.k8s.io
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: pod-auditor-agent
  namespace: prod-incidents
spec:
  replicas: 1
  selector:
    matchLabels:
      app: pod-auditor-agent
  template:
    metadata:
      labels:
        app: pod-auditor-agent
    spec:
      serviceAccountName: pod-auditor
      tolerations:
        - key: "workload"
          operator: "Equal"
          value: "critical"
          effect: "NoSchedule"
      containers:
        - name: kubectl-agent
          image: bitnami/kubectl:latest
          command: ["sh", "-c", "while true; do kubectl get pods -n prod-incidents || exit 1; sleep 10; done"]
EOF
