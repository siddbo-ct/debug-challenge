#!/bin/bash
set -e

# 1 & 2. Verify payment-worker is Ready (confirms taint toleration + Secret key fix)
PAYMENT_READY=$(kubectl get deployment payment-worker -n prod-incidents -o jsonpath='{.status.readyReplicas}')
if [ "$PAYMENT_READY" != "1" ]; then
  echo "Deployment payment-worker is not Ready (check node taint/toleration and Secret key reference)."
  exit 1
fi

# 3. Verify cache-warmer is Ready and not OOMKilled
CACHE_READY=$(kubectl get deployment cache-warmer -n prod-incidents -o jsonpath='{.status.readyReplicas}')
if [ "$CACHE_READY" != "1" ]; then
  echo "Deployment cache-warmer is not Ready (check container exit status / memory limits)."
  exit 1
fi

# 4. Verify pod-auditor ServiceAccount has RBAC permission to list pods and agent is Ready
CAN_LIST=$(kubectl auth can-i list pods -n prod-incidents --as=system:serviceaccount:prod-incidents:pod-auditor)
if [ "$CAN_LIST" != "yes" ]; then
  echo "ServiceAccount pod-auditor still cannot list pods in prod-incidents (check RBAC Role)."
  exit 1
fi

AGENT_READY=$(kubectl get deployment pod-auditor-agent -n prod-incidents -o jsonpath='{.status.readyReplicas}')
if [ "$AGENT_READY" != "1" ]; then
  echo "Deployment pod-auditor-agent is not Ready."
  exit 1
fi

exit 0
