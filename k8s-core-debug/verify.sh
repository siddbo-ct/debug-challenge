#!/bin/bash
set -e

# 1 & 2. Check backend-api Deployment is scheduled AND Ready (1/1)
READY_REPLICAS=$(kubectl get deployment backend-api -n core-debug -o jsonpath='{.status.readyReplicas}')
if [ "$READY_REPLICAS" != "1" ]; then
  echo "Deployment backend-api does not have 1 Ready replica (check scheduling/resources and readinessProbe)."
  exit 1
fi

# 3. Check backend-svc has an active Endpoint IP
ENDPOINTS=$(kubectl get endpoints backend-svc -n core-debug -o jsonpath='{.subsets[*].addresses[*].ip}')
if [ -z "$ENDPOINTS" ]; then
  echo "Service backend-svc has no active endpoints (check Service selector labels)."
  exit 1
fi

# 4. Verify live network connectivity from frontend-web to backend-svc (tests NetworkPolicy)
FRONTEND_POD=$(kubectl get pods -n core-debug -l app=frontend -o jsonpath='{.items[0].metadata.name}')
if ! kubectl exec -n core-debug "$FRONTEND_POD" -- curl -s --max-time 3 http://backend-svc > /dev/null; then
  echo "Traffic from frontend-web to http://backend-svc failed or timed out (check NetworkPolicy)."
  exit 1
fi

exit 0
