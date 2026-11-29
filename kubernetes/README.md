# SmartRecruit on Kubernetes

Everything the platform needs runs in the `smartrecruit` namespace: the eight Spring Boot services, the web app, PostgreSQL, Kafka and MinIO.

```text
kubernetes/
  base/                  shared manifests (one Deployment + Service per service, data stores, ConfigMap, Ingress)
  overlays/local/        your PC: development secrets, one replica each, no ingress (one port-forward)
  overlays/production/   a cloud cluster: your Secret, your host, your registry
```

| File in `base/` | What it runs |
|---|---|
| `namespace.yaml`, `config.yaml` | Namespace and the shared, non-secret settings (`smartrecruit-config`) |
| `secrets.example.yaml` | Template for the `smartrecruit-secrets` Secret (production creates it by hand) |
| `infra/postgres.yaml` | PostgreSQL with one database per service, created on first start |
| `infra/kafka.yaml` | Kafka (KRaft, single node) for the `smartrecruit.domain-events` topic |
| `infra/minio.yaml` | MinIO for private CV and employment-proof files |
| `*-service.yaml` | One Deployment and one ClusterIP Service per backend service, all on port 8080 |
| `api-gateway/` | The public API entry point |
| `frontend.yaml` | The Angular app served by nginx, which also forwards `/api` and `/ws` to the gateway |
| `ingress.yaml` | `https://<host>/` to the app, `/api` and the interview-room WebSockets (`/ws`) to the gateway |

Services find each other through Kubernetes DNS (`http://recruitment-service:8080`, …). No Eureka or discovery client is needed.

## Run it on your PC

You need a local cluster that `kubectl` points at (kind, minikube, k3d, or the Kubernetes option of your container tool) and about 6 GB of free memory.

1. **Build the images** from the backend folder (it also builds the web app from `../SmartRecruit-Stitch-Angular`):
   ```text
   k8s-build-images.bat             (Docker / Kiri engine shared with the cluster)
   k8s-build-images.bat kind        (kind: also loads the images into the cluster named "smartrecruit")
   k8s-build-images.bat minikube    (minikube: also loads the images)
   ```
2. **Deploy and open it:**
   ```text
   k8s-deploy-local.bat
   ```
   It applies `overlays/local`, waits until every pod is ready and forwards **http://localhost:8080**.
   Sign in as `admin@smartrecruit.local` / `Admin@SmartRecruit2026`.
3. **Remove it** (data included): `k8s-delete-local.bat`

The same by hand: `kubectl apply -k kubernetes/overlays/local` then `kubectl -n smartrecruit port-forward svc/frontend 8080:80`.

## Deploy on a cloud cluster

### 1. Build and push the images

From the backend repository root, once per service:

```text
docker build -t <registry>/smartrecruit/identity-service:<tag> --build-arg MODULE=services/identity-service --build-arg APP_JAR=identity-service .
```

Repeat for `recruitment-service`, `candidate-ai-service`, `subscription-service`, `interview-service`, `notification-service`, `analytics-service` and `api-gateway`. Build the frontend from `SmartRecruit-Stitch-Angular` with its own `Dockerfile` as `smartrecruit/frontend`. Push them, then set the registry and tag in the `images:` list of `overlays/production/kustomization.yaml`.

### 2. Create the Secret

```text
kubectl create namespace smartrecruit
kubectl -n smartrecruit create secret generic smartrecruit-secrets \
  --from-literal=identity-jwt-secret="$(openssl rand -base64 48)" \
  --from-literal=postgres-password='<strong password>' \
  --from-literal=admin-password='<strong password>' \
  --from-literal=minio-root-user='smartrecruit' \
  --from-literal=minio-root-password='<strong password>'
```

### 3. Set your host and deploy

Replace `smartrecruit.example.com` in `base/ingress.yaml`, and `CORS_ALLOWED_ORIGINS` and `INTERVIEW_ROOM_ALLOWED_ORIGINS` in `base/config.yaml`. The cluster needs the NGINX ingress controller (and cert-manager, or a `smartrecruit-tls` Secret, for HTTPS). Then:

```text
kubectl apply -k kubernetes/overlays/production
kubectl -n smartrecruit get pods -w
```

Services become ready when `/actuator/health` answers (database reachable). Start-up probes give each Java service up to three minutes.

## Notes for production

- **Managed data stores:** to use a managed PostgreSQL, Kafka or S3, remove the matching `infra/` file from `base/kustomization.yaml` and change the URLs in the services and `base/config.yaml`.
- **Scaling:** the gateway and frontend are stateless and can scale freely. Recruitment drains its event outbox with a scheduler and Identity creates the first administrator at start-up, so keep those at one replica unless you add leader election.
- **Video interviews:** browsers talk to each other directly (WebRTC); the cluster only relays set-up messages. Candidates on strict company networks may need a TURN server: set `INTERVIEW_TURN_URL`, `INTERVIEW_TURN_USERNAME` and `INTERVIEW_TURN_CREDENTIAL` on interview-service. Keep interview-service at one replica (rooms live in memory).
- **Resilience:** Interview calls Recruitment through a Feign client with 2 s connect and 5 s read timeouts, one retry for network errors on GET requests, and a circuit breaker that fails fast with a 503 when Recruitment is down.
