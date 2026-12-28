#!/bin/bash
set -e

# 1. Verify PVC is Bound
PVC_STATUS=$(kubectl get pvc app-data-pvc -n debug-challenge -o jsonpath='{.status.phase}')
if [ "$PVC_STATUS" != "Bound" ]; then
  echo "PVC app-data-pvc is not Bound (current: $PVC_STATUS)"
  exit 1
fi

# 2. Verify Deployment has 1 Ready replica
READY_REPLICAS=$(kubectl get deployment web-frontend -n debug-challenge -o jsonpath='{.status.readyReplicas}')
if [ "$READY_REPLICAS" != "1" ]; then
  echo "Deployment web-frontend does not have 1 ready replica"
  exit 1
fi

# 3. Verify Service has active Endpoints
ENDPOINTS=$(kubectl get endpoints web-service -n debug-challenge -o jsonpath='{.subsets[*].addresses[*].ip}')
if [ -z "$ENDPOINTS" ]; then
  echo "Service web-service has no active endpoints"
  exit 1
fi

exit 0
