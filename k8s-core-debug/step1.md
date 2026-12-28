## Objectives
Investigate the `core-debug` namespace and fix all four issues preventing `frontend-web` from reaching `backend-svc`:
1. Resolve why `backend-api` cannot be scheduled onto the node.
2. Fix the container health check so `backend-api` becomes `Ready`.
3. Ensure `backend-svc` routes traffic to the `backend-api` pod.
4. Allow `frontend-web` to communicate with `backend-svc` on port `80`.

Test connectivity with:
`kubectl exec -n core-debug deploy/frontend-web -- curl -sI --max-time 3 http://backend-svc`

Click **Check** when finished.
