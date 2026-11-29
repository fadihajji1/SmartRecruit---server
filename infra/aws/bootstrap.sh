#!/bin/bash
# EC2 user data: turns a fresh Ubuntu 24.04 server into a single-node k3s cluster for SmartRecruit.
# Installs: AWS CLI, swap, k3s (with Traefik), cert-manager + Let's Encrypt issuer,
# a timer that refreshes the ECR pull secret, and the application Secret (random passwords,
# the administrator password is stored in SSM Parameter Store at /smartrecruit/admin-password).
set -euxo pipefail
exec > >(tee /var/log/smartrecruit-bootstrap.log) 2>&1

TOKEN=$(curl -sX PUT http://169.254.169.254/latest/api/token -H 'X-aws-ec2-metadata-token-ttl-seconds: 300')
md() { curl -s -H "X-aws-ec2-metadata-token: $TOKEN" "http://169.254.169.254/latest/meta-data/$1"; }
REGION=$(md placement/region)
mkdir -p /opt/smartrecruit
echo "$REGION" > /opt/smartrecruit/region
# OVERLAY can be set at the top of the user data: aws (default) or aws-lab (AWS Academy Learner Lab, smaller server)
echo "${OVERLAY:-aws}" > /opt/smartrecruit/overlay

apt-get update -y
DEBIAN_FRONTEND=noninteractive apt-get install -y unzip curl jq openssl
curl -sSL https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip -o /tmp/awscli.zip
unzip -q /tmp/awscli.zip -d /tmp && /tmp/aws/install --update

# 4 GB swap: eight JVMs start at the same time on the first deploy
if [ ! -f /swapfile ]; then
  fallocate -l 4G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

# Traefik: no read timeout, so interview-room WebSockets and large uploads stay open
mkdir -p /var/lib/rancher/k3s/server/manifests
cat > /var/lib/rancher/k3s/server/manifests/traefik-config.yaml <<'YAML'
apiVersion: helm.cattle.io/v1
kind: HelmChartConfig
metadata:
  name: traefik
  namespace: kube-system
spec:
  valuesContent: |-
    ports:
      web:
        transport:
          respondingTimeouts:
            readTimeout: 0
      websecure:
        transport:
          respondingTimeouts:
            readTimeout: 0
YAML

curl -sfL https://get.k3s.io | INSTALL_K3S_EXEC="server --write-kubeconfig-mode 644" sh -
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
until kubectl get nodes 2>/dev/null | grep -q ' Ready'; do sleep 5; done
echo 'export KUBECONFIG=/etc/rancher/k3s/k3s.yaml' > /etc/profile.d/k3s.sh

# HTTPS certificates
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.16.2/cert-manager.yaml
kubectl -n cert-manager rollout status deploy/cert-manager-webhook --timeout=300s
until kubectl apply -f - <<'YAML'
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: letsencrypt
spec:
  acme:
    server: https://acme-v02.api.letsencrypt.org/directory
    privateKeySecretRef:
      name: letsencrypt-account
    solvers:
      - http01:
          ingress:
            ingressClassName: traefik
YAML
do sleep 10; done

# pull images from ECR: the token lasts 12 hours, refresh it every 6
cat > /usr/local/bin/ecr-refresh <<'SH'
#!/bin/bash
set -euo pipefail
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
REGION=$(cat /opt/smartrecruit/region)
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
REGISTRY="$ACCOUNT.dkr.ecr.$REGION.amazonaws.com"
kubectl get namespace smartrecruit >/dev/null 2>&1 || kubectl create namespace smartrecruit
kubectl -n smartrecruit create secret docker-registry ecr-pull --docker-server="$REGISTRY" --docker-username=AWS \
  --docker-password="$(aws ecr get-login-password --region "$REGION")" --dry-run=client -o yaml | kubectl apply -f -
kubectl -n smartrecruit patch serviceaccount default -p '{"imagePullSecrets":[{"name":"ecr-pull"}]}'
SH
chmod +x /usr/local/bin/ecr-refresh
cat > /etc/systemd/system/ecr-refresh.service <<'U'
[Unit]
Description=Refresh the ECR pull secret for SmartRecruit
[Service]
Type=oneshot
ExecStart=/usr/local/bin/ecr-refresh
U
cat > /etc/systemd/system/ecr-refresh.timer <<'U'
[Unit]
Description=Refresh the ECR pull secret every 6 hours
[Timer]
OnBootSec=1min
OnUnitActiveSec=6h
[Install]
WantedBy=timers.target
U
systemctl daemon-reload && systemctl enable --now ecr-refresh.timer
/usr/local/bin/ecr-refresh

# application secrets, generated once on the server and never stored in Git
if ! kubectl -n smartrecruit get secret smartrecruit-secrets >/dev/null 2>&1; then
  ADMIN_PASSWORD="Sr-$(openssl rand -hex 9)"
  kubectl -n smartrecruit create secret generic smartrecruit-secrets \
    --from-literal=identity-jwt-secret="$(openssl rand -base64 48)" \
    --from-literal=postgres-password="$(openssl rand -hex 16)" \
    --from-literal=admin-password="$ADMIN_PASSWORD" \
    --from-literal=minio-root-user=smartrecruit \
    --from-literal=minio-root-password="$(openssl rand -hex 16)"
  aws ssm put-parameter --region "$REGION" --name /smartrecruit/admin-password --type SecureString \
    --value "$ADMIN_PASSWORD" --overwrite
fi
# pull-based releases: every 2 minutes the server checks S3 for a new backend or web app tag and deploys it,
# so pipelines and scripts only upload; nothing needs to reach into the server
cat > /usr/local/bin/smartrecruit-sync <<'SH'
#!/bin/bash
set -euo pipefail
exec 9>/run/smartrecruit-sync.lock; flock -n 9 || exit 0
STATE=/opt/smartrecruit; REGION=$(cat $STATE/region)
BUCKET="smartrecruit-deploy-$(aws sts get-caller-identity --query Account --output text)"
touch $STATE/tags; source $STATE/tags
want() { aws s3 cp "s3://$BUCKET/release/$1" - --region "$REGION" 2>/dev/null | tr -d '[:space:]' || true; }
BACKEND=$(want backend); FRONTEND=$(want frontend)
[ -n "$BACKEND$FRONTEND" ] || exit 0
aws s3 cp "s3://$BUCKET/deploy.sh" $STATE/deploy.sh --region "$REGION" --quiet
if [ -n "$BACKEND" ] && [ "$BACKEND" != "${BACKEND_TAG:-}" ]; then bash $STATE/deploy.sh backend "$BACKEND"; source $STATE/tags; fi
if [ -n "$FRONTEND" ] && [ "$FRONTEND" != "${FRONTEND_TAG:-}" ] && [ -d $STATE/bundle/kubernetes ]; then bash $STATE/deploy.sh frontend "$FRONTEND"; fi
SH
chmod +x /usr/local/bin/smartrecruit-sync
cat > /etc/systemd/system/smartrecruit-sync.service <<'U'
[Unit]
Description=Deploy new SmartRecruit releases from S3
[Service]
Type=oneshot
ExecStart=/usr/local/bin/smartrecruit-sync
U
cat > /etc/systemd/system/smartrecruit-sync.timer <<'U'
[Unit]
Description=Check for new SmartRecruit releases every 2 minutes
[Timer]
OnBootSec=2min
OnUnitActiveSec=2min
[Install]
WantedBy=timers.target
U
systemctl daemon-reload && systemctl enable --now smartrecruit-sync.timer
touch /opt/smartrecruit/bootstrap-done
echo "bootstrap complete"
