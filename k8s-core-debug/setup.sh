#!/bin/bash

cat << 'EOF' | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: core-debug
---
# ISSUE 1: Resource Request exceeds node capacity (64Gi memory request on a 2GB/4GB lab node)
# Result: backend-api pod is stuck in Pending (Insufficient memory)
apiVersion: apps/v1
kind: Deployment
metadata:
  name: backend-api
  namespace: core-debug
spec:
  replicas: 1
  selector:
    matchLabels:
      app: backend
      tier: api
  template:
    metadata:
      labels:
        app: backend
        tier: api
    spec:
      containers:
        - name: nginx
          image: nginx:1.25-alpine
          ports:
            - containerPort: 80
          resources:
            requests:
              cpu: "100m"
              memory: "64Gi"
            limits:
              cpu: "250m"
              memory: "64Gi"
          # ISSUE 2: Readiness probe hits wrong port (8080 instead of 80) and non-existent path (/health)
          # Result: Once scheduled, pod stays Running 0/1 Ready
          readinessProbe:
            httpGet:
              path: /health
              port: 8080
            initialDelaySeconds: 2
            periodSeconds: 3
---
# ISSUE 3: Service selector has a typo (tier: backend-api instead of tier: api)
# Result: backend-svc has <none> endpoints
apiVersion: v1
kind: Service
metadata:
  name: backend-svc
  namespace: core-debug
spec:
  selector:
    app: backend
    tier: backend-api
  ports:
    - protocol: TCP
      port: 80
      targetPort: 80
---
# Client Pod (frontend) that needs to reach backend-svc
apiVersion: apps/v1
kind: Deployment
metadata:
  name: frontend-web
  namespace: core-debug
spec:
  replicas: 1
  selector:
    matchLabels:
      app: frontend
      tier: web
  template:
    metadata:
      labels:
        app: frontend
        tier: web
    spec:
      containers:
        - name: client
          image: curlimages/curl:8.5.0
          command: ["sleep", "3600"]
---
# ISSUE 4: NetworkPolicy only allows ingress from role=gateway, blocking app=frontend
# Result: curl from frontend-web to http://backend-svc times out
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-frontend-to-backend
  namespace: core-debug
spec:
  podSelector:
    matchLabels:
      app: backend
  policyTypes:
    - Ingress
  ingress:
    - from:
        - podSelector:
            matchLabels:
              role: gateway
      ports:
        - protocol: TCP
          port: 80
EOF
