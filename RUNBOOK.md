# Runbook: hello-app

Flask web service running on Kubernetes (minikube) with Datadog APM instrumentation.

## Overview

| | |
|-|-|
| **Service** | `hello-app` |
| **Language** | Python 3.12 / Flask |
| **Port** | 5000 (container), 8080 (NodePort) |
| **Observability** | Datadog APM, log collection |
| **Environment** | minikube (local) |
| **DD Site** | ap2.datadoghq.com |

## Endpoints

| Path | Method | Description |
|------|--------|-------------|
| `/` | GET | Returns `{"message": "hello from flask on minikube"}` |
| `/healthz` | GET | Returns `{"status": "ok"}` — used for readiness and liveness probes |
| `/error` | GET | Throws a `RuntimeError` (intentional 500 for tracing tests) |

## Prerequisites

- [minikube](https://minikube.sigs.k8s.io/) running: `minikube start`
- [Datadog Operator](https://docs.datadoghq.com/containers/datadog_operator/) installed in cluster
- Kubernetes secret `datadog-secret` with key `api-key` present in the default namespace:
  ```bash
  kubectl create secret generic datadog-secret --from-literal api-key=<DD_API_KEY>
  ```

## Deploy

```bash
make deploy
```

This builds the Docker image inside minikube's image store, applies `app.yaml` and `datadog-agent.yaml`,
then restarts the deployment to pick up the new image.

To deploy only the Datadog agent:
```bash
kubectl apply -f datadog-agent.yaml
```

To deploy only the application:
```bash
kubectl apply -f app.yaml
kubectl rollout restart deployment/hello-app
```

## Get the Service URL

```bash
make url
# or
minikube service hello-app --url
```

## Common Operations

### Check pod status
```bash
kubectl get pods -l app=hello-app
```

### View logs
```bash
kubectl logs -l app=hello-app --tail=100 -f
```

### Check rollout status
```bash
kubectl rollout status deployment/hello-app
```

### Roll back a bad deploy
```bash
kubectl rollout undo deployment/hello-app
```

### Scale replicas
```bash
kubectl scale deployment/hello-app --replicas=<n>
```

### Force a pod restart
```bash
kubectl rollout restart deployment/hello-app
```

### Test the error endpoint (triggers a 500 trace in Datadog)
```bash
make error
# or
curl $(minikube service hello-app --url)/error
```

## Health Checks

Both readiness and liveness probes call `GET /healthz`. A healthy response is:
```json
{"status": "ok"}
```

If the probe fails:
1. Check pod logs: `kubectl logs -l app=hello-app`
2. Exec into the container: `kubectl exec -it <pod> -- bash`
3. Curl the endpoint directly from inside: `curl localhost:5000/healthz`

## Observability

### Datadog APM

Traces are available at [ap2.datadoghq.com](https://ap2.datadoghq.com) under:
- **Service:** `hello-app`
- **Environment:** `dev`

Trace IDs are injected into logs (`DD_LOGS_INJECTION=true`), so APM spans link directly to log lines.

Sampling is set to 100% (`DD_TRACE_SAMPLE_RATE=1`). Lower this in high-traffic environments.

### Logs

Datadog agent collects all container logs (`containerCollectAll: true`). Filter in Datadog with:
```
service:hello-app env:dev
```

### Datadog Agent health

```bash
kubectl get datadogagent datadog
kubectl describe datadogagent datadog
```

If the agent pod is not running:
```bash
kubectl get pods -l app.kubernetes.io/name=datadog-agent
kubectl logs -l app.kubernetes.io/name=datadog-agent
```

## Troubleshooting

### Pods stuck in `Pending`
- Check node resources: `kubectl describe node minikube`
- Check events: `kubectl get events --sort-by=.lastTimestamp`

### `ImagePullBackOff` or `ErrImageNeverPull`
The image must exist in minikube's image store (`imagePullPolicy: Never`).
Rebuild: `make build`

### 500 errors in production-like testing
Use `make error` intentionally to generate 500 traces. If unexpected 500s appear:
1. Check logs: `kubectl logs -l app=hello-app`
2. Check APM traces in Datadog for the full stack trace

### Datadog agent not receiving traces
1. Confirm `DD_AGENT_HOST` resolves: the pod uses `status.hostIP` to reach the agent
2. Check agent is running on the same node: `kubectl get pods -o wide`
3. Verify APM is enabled in `datadog-agent.yaml` under `features.apm`

### `.env` / API key issues
The Datadog API key must be in the `datadog-secret` Kubernetes secret, not just `.env`.
`.env` is only for local `python app.py` runs. Confirm the secret:
```bash
kubectl get secret datadog-secret
```

## Build Reference

```bash
make build    # Build Docker image into minikube image store
make deploy   # build + kubectl apply + rollout restart
make url      # Print the NodePort URL
make error    # Hit /error to generate a 500 trace
```
