# SmartRecruit runbook

Commands run in PowerShell from the backend repository. `aws-key.txt` (one folder above the repository) holds the Learner Lab keys and is never committed.

## Deploy to another lab or from another PC

1. On the new PC: `git clone https://github.com/MortadhaBoufaied/SmartRecruit-backend.git` in an empty folder (GitHub access to both private repositories is needed).
2. Start the Learner Lab, then double-click `deploy-aws.bat`. It installs the tools, asks for the keys (copied to the clipboard), creates the infrastructure, builds, deploys and tests.
3. Images are built by Docker if it is running, otherwise by GitHub Actions. With GitHub Actions the AWS secrets of both repositories are replaced: later pushes deploy to the new lab.

Run `deploy-aws.bat` again at each session. `deploy-aws.bat -CheckOnly` creates nothing. A new lab gets a new address, new passwords and an empty database. The SSH key is `~/.ssh/smartrecruit-lab-<account>.pem`.
## Start a lab session

1. Start the lab, paste the new keys into `aws-key.txt`.
2. `.\scripts\update-github-secrets.ps1`
3. If your public IP changed: `.\scripts\tf.ps1 lab apply -auto-approve`
4. `.\scripts\lab-start.ps1`, then `.\scripts\smoke-test.ps1`

## Deploy

Push to `production-ready` (pipeline), or `.\scripts\release.ps1` from the PC.

For manual `kubectl` use: `.\scripts\kubeconfig.ps1; $env:KUBECONFIG = "$HOME\.kube\smartrecruit-lab.yaml"`

Never patch a Helm-managed object by hand: Helm merges the patch with the next chart and the upgrade can be rejected. Change the chart and release it.

## Roll back

A failed release rolls back automatically. To return to an earlier good release, publish its tag again:

```powershell
. .\scripts\aws-env.ps1
[IO.File]::WriteAllText("$env:TEMP\marker.txt", "<previous-sha>@rollback-$(Get-Date -Format yyyyMMddHHmm)", (New-Object Text.ASCIIEncoding))
aws s3 cp "$env:TEMP\marker.txt" "s3://$SR_BUCKET/release/backend"
```

Emergency, on the server: `sudo helm -n smartrecruit --kubeconfig /etc/rancher/k3s/k3s.yaml rollback smartrecruit <revision>`.

## Back up and restore

`.\scripts\backup-now.ps1` runs a backup now. To check a dump in a scratch database:

```powershell
. .\scripts\aws-env.ps1 -Quiet; $env:KUBECONFIG = "$HOME\.kube\smartrecruit-lab.yaml"
$latest = ((aws s3 ls "s3://$SR_BUCKET/backups/postgres/" | Select-Object -Last 1).Trim() -split '\s+')[-1]
Push-Location $env:TEMP
aws s3 cp "s3://$SR_BUCKET/backups/postgres/${latest}identity_db.dump" identity_db.dump
kubectl -n smartrecruit cp identity_db.dump postgres-0:/tmp/identity_db.dump
Pop-Location
kubectl -n smartrecruit exec postgres-0 -- sh -c "createdb -U smartrecruit restore_test && pg_restore -U smartrecruit -d restore_test /tmp/identity_db.dump && psql -U smartrecruit -d restore_test -c 'select count(*) from users;'; dropdb -U smartrecruit restore_test; rm -f /tmp/identity_db.dump"
```

For a real restore, scale the owning service to 0 and use `pg_restore --clean --if-exists -d <database>`. This overwrites live data: take a backup first.

## Logs

- Kibana: `https://kibana.<host>`, user `admin`, password in SSM (`/smartrecruit/lab/kibana-password`).
- `kubectl -n smartrecruit logs deploy/<service>`
- Deployments: `ssh ... "sudo journalctl -u smartrecruit-sync -n 100 --no-pager"`

## Certificates

Renewed automatically. Check with `kubectl get certificate -A`; on a problem, `kubectl describe challenge -A`. Test configuration changes with the `letsencrypt-staging` issuer first (rate limits).

## Scale

The gateway and web app scale automatically (HPA). Change other services in `values-aws.yaml` (`services.<name>.replicas`) and release. Keep `interview-service` at 1.

## Rebuild from zero

`tf.ps1 bootstrap apply`, `tf.ps1 lab apply`, wait for `/opt/smartrecruit/bootstrap-done`, `kubeconfig.ps1`, `tf.ps1 lab-k8s apply`, `release.ps1`, restore a backup. A new Elastic IP changes the host name.

## Stop and destroy

- Stop: `.\scripts\lab-stop.ps1` (data kept).
- Destroy, only when decided: download the backups, `tf.ps1 lab-k8s destroy`, empty the release bucket, `tf.ps1 lab destroy`, then delete the bucket by hand. Keep the state bucket.
