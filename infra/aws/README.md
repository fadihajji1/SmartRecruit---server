# SmartRecruit on AWS: k3s on one EC2 server

```text
 GitHub (backend, frontend)
   │  push
   ▼
 GitHub Actions ── OIDC (no stored keys) ──► IAM role smartrecruit-github-deploy
   │ build + test                │
   │ docker build                ├─► Amazon ECR   smartrecruit/<service> images (last 15 kept, scanned on push)
   │                             └─► Amazon S3    smartrecruit-deploy-<account>  release bundles + release/backend, release/frontend tags
   ▼                                                    ▲
 EC2 server: smartrecruit-sync timer checks S3 every 2 minutes and runs deploy.sh for a new tag (pull-based: no SSH, no open admin port)
 EC2 t3.xlarge, Ubuntu 24.04, eu-west-3 (Paris), Elastic IP, role smartrecruit-k3s-server
   └─ k3s (single-node Kubernetes)
        ├─ Traefik ingress + cert-manager (Let's Encrypt HTTPS on https://<ip-with-dashes>.sslip.io)
        └─ namespace smartrecruit (kubernetes/overlays/aws)
             web app (nginx) · api-gateway · 7 services · PostgreSQL (7 databases) · Kafka · MinIO
```

| AWS resource | Name | Purpose |
|---|---|---|
| ECR repositories | `smartrecruit/<service>`, `smartrecruit/frontend` | Docker images |
| S3 bucket | `smartrecruit-deploy-<account>` | Release bundles read by the server |
| IAM OIDC provider | `token.actions.githubusercontent.com` | Lets GitHub Actions sign in without access keys |
| IAM role | `smartrecruit-github-deploy` | Assumed by the SmartRecruit repositories only: push images, upload releases, run the deploy |
| IAM role + instance profile | `smartrecruit-k3s-server` | The server: Systems Manager, pull from ECR, read releases, store the admin password |
| Security group | `smartrecruit-web` | Ports 80 and 443 only |
| EC2 instance | `smartrecruit-k3s` (tag `Project=smartrecruit`) | k3s, set up by `bootstrap.sh` as user data |
| Elastic IP | `smartrecruit-ip` | Fixed public address, so the host name and certificate never change |
| SSM parameter | `/smartrecruit/admin-password` | First administrator's password (encrypted) |

## Files

| File | Role |
|---|---|
| `bootstrap.sh` | EC2 user data: swap, k3s, Traefik timeouts, cert-manager, ECR pull secret timer, random application secrets |
| `deploy.sh` | On the server: `deploy.sh backend <sha>` or `deploy.sh frontend <sha>`, renders `kubernetes/overlays/aws` (or `aws-lab`) with the ECR images, host and origins, applies it and waits for every rollout. Started by `smartrecruit-sync` when `release/backend` or `release/frontend` in S3 changes |
| `run-on-server.sh` | Optional: runs any command on the server through Systems Manager |
| `learner-lab/smartrecruit-lab.bat` | Everything for an AWS Academy Learner Lab, run from your PC (see below) |
| `iam/*.json` | The two IAM policies |

## Pipelines

* Backend (`.github/workflows/ci-cd.yml`): compile and package → tests (PostgreSQL service, reported) → build and push the 8 images → publish the release (`release/backend` = commit).
* Frontend (`SmartRecruit-Stitch-Angular/.github/workflows/ci-cd.yml`): production build → push `smartrecruit/frontend` → publish `release/frontend`.
* Sign-in: the OIDC role `smartrecruit-github-deploy` (personal account). On a Learner Lab, OIDC roles cannot be created: add `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` and `AWS_SESSION_TOKEN` as repository secrets and the variable `AWS_REGION=us-east-1` (renew the secrets at each lab session).
* Pull requests only build and test. Deploys run on pushes to `main` and `production-ready`, through the `production` environment (add required reviewers there in GitHub to approve each release).

## Day-to-day

* Administrator password: `aws ssm get-parameter --name /smartrecruit/admin-password --with-decryption --region eu-west-3 --query Parameter.Value --output text`
* Shell on the server: AWS console → EC2 → the instance → Connect → Session Manager (then `sudo -i`, `kubectl -n smartrecruit get pods`).
* Pause costs: stop the instance (data is kept on its disk; the Elastic IP keeps the address). Start it again and the cluster comes back by itself.
* Cost (eu-west-3, running all month): t3.xlarge about $138, 80 GB gp3 disk about $7, public IPv4 about $4, ECR and S3 under $1.

## AWS Academy Learner Lab

The Learner Lab cannot create IAM roles, only runs in us-east-1 / us-west-2, gives temporary keys and stops the server
when the session ends. `learner-lab/smartrecruit-lab.bat` handles all of it from your PC:

1. Start the lab, open **AWS Details > AWS CLI** and paste the three lines into `aws-key.txt` in the folder that contains
   `SmartRecruit---server-master` (never inside a repository).
2. Install the AWS CLI v2 once, and start Kiri (Docker) for the image builds.
3. Run `infra\aws\learner-lab\smartrecruit-lab.bat` (first time 30 to 45 minutes):
   registries, bucket, firewall, Elastic IP, a t3.large server with the lab's `LabInstanceProfile`, then the 9 images
   and a release. It prints the address (`https://<ip>.sslip.io`) and the administrator password.
4. Later: `smartrecruit-lab.bat release` publishes your current code, `smartrecruit-lab.bat status` shows the state.

The server uses `kubernetes/overlays/aws-lab` (smaller Java heaps for 8 GB). When the lab session ends the server stops;
starting the lab again starts it, and everything comes back by itself (same address, same data).
