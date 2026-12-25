# User Guide

## Local (free) mode
Prerequisites: Docker, kind, kubectl, helm.
1. `make local-up` (or `local/bootstrap.ps1`) creates the kind cluster and installs Argo CD.
2. Port-forward: `kubectl -n argocd port-forward svc/argocd-server 8080:443`; initial password: `kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}"` (base64 decode).
3. Apply the root app: `kubectl apply -f gitops/root-app.yaml`.
4. Tear down: `make local-down`.

### Run the two-app local demo
Prerequisites: Docker, kind, kubectl, Helm, and a Git remote Argo CD can read. Replace `bearboy123/gitops-aks-platform` with the repository URL in `gitops/root-app.yaml`, `gitops/applicationset.yaml`, `gitops/apps/monitoring.yaml`, and `local/applicationset-local.yaml`, then push the changes to `main`.

1. Start the kind cluster: `make local-up` on Bash, or `./local/bootstrap.ps1` in PowerShell.
2. From the project root, run `bash local/deploy-local.sh` or `./local/deploy-local.ps1`. The scripts build both root Dockerfiles, load the images into the `gitops-local` kind cluster, apply the root app and the kind-only local ApplicationSet, wait for both deployments, and check their health endpoints.
3. Optional: set `CICD_DIR` and `COPILOT_DIR` before running the script to use different project directories. Relative paths are resolved from this project directory; absolute paths are also accepted. Defaults are `../01-cicd-pipeline-visualizer` and `../07-ai-knowledge-copilot`.
4. Open http://cicd.localtest.me and http://copilot.localtest.me. The CI/CD visualizer uses local PostgreSQL credentials and a blank GitHub token; Copilot uses fake AI providers and an empty local index. Enter `local-kind-demo-key` in Copilot's API key field. These values are for kind only.
5. To inspect Argo CD, port-forward with `kubectl -n argocd port-forward svc/argocd-server 8080:443`. The `local-cicd-visualizer` and `local-copilot` apps should become Synced and Healthy.
6. Remove the cluster with `make local-down`.

The local ApplicationSet lives under `local/` and is applied only by these deploy scripts; the shared GitOps ApplicationSet continues to generate only `dev` and `prod`.

### Demo app: podinfo through Argo CD
1. Apply the demo Application: `kubectl apply -f gitops/demo/podinfo-app.yaml`.
2. Open Argo CD (step 2 above) and wait for `podinfo` to show Synced and Healthy.
3. Open http://podinfo.localtest.me. The page shows the message "Hello from GitOps".
4. Change the message: edit `ui.message` in `gitops/demo/podinfo-app.yaml`, then run `kubectl apply -f gitops/demo/podinfo-app.yaml` again.
5. Watch the sync in Argo CD (status moves to OutOfSync, then Synced) and refresh http://podinfo.localtest.me.

Note: the values are inline in the Application, so Argo CD does not pull them from Git yet. The Git-driven loop (Argo CD pulls from the repository) comes with the app-of-apps in Phase 4.

## Azure mode
1. `az login`; set `ARM_SUBSCRIPTION_ID`.
2. Create the remote state storage account and `tfstate` container outside this Terraform configuration. Grant your Azure identity Storage Blob Data Contributor on the container.
3. From `infra`, copy `backend.example.hcl` to `backend.hcl` and replace the resource group and storage account placeholders with the existing backend resource names. The local `backend.hcl` is gitignored.
4. Run `terraform init -backend-config=backend.hcl`, then `terraform plan -var-file=environments/dev.tfvars` (or `prod.tfvars`). Replace the example `acr_name` with a globally unique name before applying.
5. Review the plan carefully; only apply when you intend to create Azure resources. Costs start after apply.
6. Configure one Argo CD control plane with network access to both AKS clusters. Get both contexts with `az aks get-credentials`, then register and label the destinations:
	`argocd cluster add <dev-context> --name gitops-aks-dev --label gitops-aks-platform=true --label environment=dev`
	`argocd cluster add <prod-context> --name gitops-aks-prod --label gitops-aks-platform=true --label environment=prod`
	The cluster-add command grants Argo CD broad cluster access; use a reviewed least-privilege credential design for production.
7. Before syncing, create `monitoring` and the four workload namespaces, then provision their Secrets through an approved secret manager. `monitoring/grafana-admin` needs `admin-user` and `admin-password`. In each `dev|prod-cicd-visualizer` namespace, provide `cicd-visualizer-secrets` with `DATABASE_URL`, `GITHUB_TOKEN`, `postgres-password`, and `password`. In each `dev|prod-copilot` namespace, provide `copilot-secrets` with the keys listed under `secrets.keys` in `charts/copilot/values.yaml`, including a non-empty `API_KEY`. The charts do not create these Secrets by default; Key Vault integration is also off by default and the Terraform Key Vault module is not wired into the root module. Never put secret values in Git or command-line arguments.
8. Apply `gitops/root-app.yaml` to the Argo CD control-plane cluster only after the destination clusters and Secrets are ready.
9. When finished, run `terraform destroy -var-file=environments/dev.tfvars` for dev, or use `prod.tfvars` for prod. This does not delete the separately managed remote state storage.

Environment files contain only non-secret Terraform inputs. Azure authentication uses `az login` and `ARM_SUBSCRIPTION_ID`; do not commit credentials or real backend configuration.

### Enforce signed application images (optional)
The ClusterPolicy is deliberately excluded from the recursive Argo root app. Enabling it is a cluster-administrator action and applies only to the two application image paths in the configured ACR.

1. Configure the image-workflow repository variables and Azure OIDC/AcrPush federation described in `docs/CONTRIBUTING.md`. Run `.github/workflows/images.yml` from `main` for both apps, then merge the generated chart image update pull request. Confirm both signed images are available in the ACR before enforcing the policy.
2. Install a Kyverno release whose support matrix includes the cluster's Kubernetes version (pinned to 1.36 in the example tfvars). Check the Kyverno release compatibility table before choosing and pinning the chart version:
	`helm repo add kyverno https://kyverno.github.io/kyverno/`
	`helm repo update`
	`helm search repo kyverno/kyverno --versions`
	`helm install kyverno kyverno/kyverno --version <compatible-chart-version> --namespace kyverno --create-namespace --wait`
3. Replace `ACR_NAME` and `bearboy123/gitops-aks-platform` in `gitops/policies/verify-images.yaml` with the ACR used by the image workflow and this platform repository's owner/name.
4. Validate the resource against the installed Kyverno CRD with `kubectl apply --dry-run=server -f gitops/policies/verify-images.yaml`, then enforce it with `kubectl apply -f gitops/policies/verify-images.yaml`.
5. Check `kubectl get clusterpolicy verify-application-images` and create or roll out the signed chart images. Pods using unsigned images from either protected path will be rejected; other images and local kind image names are not matched.

Do not enable the policy until Kyverno is healthy and the published ACR images have valid signatures. Because this ClusterPolicy uses `Enforce`, an unavailable admission controller can block matching Pod creation; maintain Kyverno availability and keep the documented recovery path available.

## Validate without Azure
`scripts/build` (terraform validate) and `scripts/test` (fmt + helm lint) need no cloud login.

## Troubleshooting
- State lock: `terraform force-unlock <id>` only if no run is active.
- Argo app OutOfSync: check `argocd app diff <name>`.
- KEDA not scaling: confirm Prometheus is reachable from the KEDA operator and the copilot exposes `http_requests_total`.
