## Objectives
Diagnose and stabilize all three deployments in the `prod-incidents` namespace:
1. **`payment-worker`**: Resolve why the pod cannot schedule onto `node01`, and fix its environment configuration error.
2. **`cache-warmer`**: Identify why the container repeatedly crashes (`CrashLoopBackOff`) and adjust its resource configuration so it stays healthy.
3. **`pod-auditor-agent`**: Fix the permissions issue preventing its `ServiceAccount` from listing pods in `prod-incidents`.

> **Important:** Click the **Check** button below to run automated validation. Clicking **Continue** without passing **Check** will skip validation and will not verify your fixes.
