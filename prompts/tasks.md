# Task prompts (paste after the system prompt)

## P1-T1 Root module
Create `infra/versions.tf` (terraform >= 1.7, azurerm ~> 3.100), `variables.tf` (`location`, `environment` validated to dev|prod, `tags` map), `main.tf` with provider block `features {}` and a resource group, `outputs.tf`. Done when `terraform -chdir=infra init -backend=false` and `validate` pass.

## P1-T2 Local kind
Create `local/kind-config.yaml` (1 control-plane, 2 workers, port mappings 80/443), `local/bootstrap.sh` and `local/bootstrap.ps1` (create cluster, helm install ingress-nginx (kind provider values) and argo-cd from `https://argoproj.github.io/argo-helm`, wait for ready). Add Makefile targets by editing `tools/bootstrap-common.ps1` for this project (`local-up`, `local-down`) and re-running it.

## P1-T3 First visible GitOps loop
Create `gitops/demo/podinfo-app.yaml`: Argo CD Application installing chart `podinfo` from `https://stefanprodan.github.io/podinfo` with values `ui.message` and ingress host `podinfo.localtest.me` (className nginx). Document in USER_GUIDE how to apply it, open Argo CD and podinfo, change `ui.message`, and watch the sync. End with How to see it.

## P2-T1 Network module
Create `infra/modules/network/{versions,main,variables,outputs}.tf`. Variables: `name_prefix` (string), `location` (string), `resource_group_name` (string), `address_space` (list(string), default `["10.20.0.0/16"]`), `aks_subnet_cidr` (default `10.20.0.0/22`), `services_subnet_cidr` (default `10.20.4.0/24`), `tags` (map(string)); validate CIDRs with `can(cidrhost(var.x, 0))`. Resources: `azurerm_virtual_network`, two `azurerm_subnet` (`aks`, `services`), `azurerm_network_security_group` with no custom rules, `azurerm_subnet_network_security_group_association` for the services subnet. Outputs: `vnet_id`, `aks_subnet_id`, `services_subnet_id`. Call it from `infra/main.tf` passing the resource group from P1-T1. `terraform fmt -recursive` and validate.

## P2-T2 [HIGH-MODEL] AKS module
Create `infra/modules/aks`: `azurerm_kubernetes_cluster` with `oidc_issuer_enabled`, `workload_identity_enabled`, network profile Azure CNI overlay, default node pool autoscaling min 1 max 3 (size from variable, default Standard_D2s_v5), azure AD RBAC. Outputs: kubelet identity object id, oidc issuer URL. Validate.

## P2-T3 ACR module
Create `infra/modules/acr` with registry (Basic) and `azurerm_role_assignment` AcrPull for the kubelet identity. Validate.

## P2-T4 Key Vault module
Create `infra/modules/keyvault` with `enable_rbac_authorization = true` and a role assignment "Key Vault Secrets User" for a given principal id. Validate.

## P2-T5 Monitoring module
Create `infra/modules/monitoring` with Log Analytics workspace (30 days retention) and output its id; connect to AKS via `oms_agent`. Validate.

## P2-T6 Environments and state
Create `infra/backend.example.hcl`, `infra/environments/dev.tfvars`, `prod.tfvars` (no ids or secrets). Document in USER_GUIDE.

## P2-T7 Linting and native tests
Add `infra/.tflint.hcl` and `infra/tests/variables.tftest.hcl` testing that an invalid `environment` value fails validation. Add the commands to docs/CONTRIBUTING.md.

## P3-T1 CI/CD visualizer chart
Create `charts/cicd-visualizer` (Chart.yaml with a Bitnami `postgresql` dependency enabled by `postgresql.enabled`, values.yaml, values-local.yaml, templates: Deployment (port 3000, liveness/readiness `GET /api/health`, env `DATABASE_URL` and `GITHUB_TOKEN` from a Secret, `CACHE_TTL_SECONDS`), Service, optional Ingress host `cicd.localtest.me`, PodDisruptionBudget, ConfigMap with `migrations/001_bookings.sql` mounted into Postgres `initdb`). Image repo/tag/resources from values. `helm lint charts/cicd-visualizer` and `helm template` must succeed.

## P3-T2 Copilot chart
Same pattern for `charts/copilot` (project 07): port 8080, probes `GET /api/health`, env from a Secret for Azure keys (empty in local values, `LLM_PROVIDER=fake`), an `emptyDir` volume at `/app/data` for the local index, Ingress host `copilot.localtest.me`. Lint.

## P3-T3 KEDA
Add `templates/scaledobject.yaml` in the copilot chart: Prometheus trigger on `sum(rate(http_requests_total{app="copilot"}[1m]))`, threshold from values, min 1, max 5, guarded by `values.keda.enabled` (false in local values).

## P3-T4 Hardening
Add default-deny NetworkPolicy plus allow rules, and pod/container `securityContext` (runAsNonRoot, readOnlyRootFilesystem, drop ALL capabilities) to both charts. Lint.

## P4-T1 [HIGH-MODEL] Argo CD apps
Create `gitops/root-app.yaml` (app-of-apps) and `gitops/applicationset.yaml` generating `dev` and `prod` apps for both charts with automated sync (prune, selfHeal). Validate YAML with `kubectl apply --dry-run=client` where possible.

## P4-T2 Monitoring stack
Create `gitops/apps/monitoring.yaml` Argo Application for kube-prometheus-stack with values `gitops/values/monitoring.yaml`.

## P4-T3 Secrets
Create `gitops/apps/secrets.yaml` (Secrets Store CSI driver + Azure provider) and a `SecretProviderClass` template in both charts using workload identity (`GITHUB_TOKEN` for cicd-visualizer; `AZURE_OPENAI_KEY` and `AZURE_SEARCH_KEY` for copilot). Document the flow in docs/ARCHITECTURE.md.

## P4-T4 Local end-to-end
Create `local/deploy-local.sh` and `local/deploy-local.ps1`: read `CICD_DIR` and `COPILOT_DIR` env vars (default `../01-cicd-pipeline-visualizer` and `../07-ai-knowledge-copilot`), `docker build` each project's root Dockerfile with tag `local`, `kind load docker-image`, apply `gitops/root-app.yaml` pointing to `values-local.yaml` files in each chart, wait for rollout, curl `http://cicd.localtest.me/api/health` and `http://copilot.localtest.me/api/health`, and exit non-zero on failure.

## P5-T1 Terraform workflow
Create `.github/workflows/terraform.yml`: on PR run fmt, init -backend=false, validate, tflint. No apply.

## P5-T2 [HIGH-MODEL] Image workflow
Create `.github/workflows/images.yml`: build matrix, Trivy (exit 1 on HIGH,CRITICAL), cosign keyless sign, push to ACR via `azure/login` with OIDC, open a PR bumping the image tag in values. Use secrets only for client/tenant/subscription ids via repo variables.

## P5-T3 Policy
Create `gitops/policies/verify-images.yaml` (Kyverno ClusterPolicy verifying cosign signatures) and document how to enable.

## P6-T1 Backstage catalog
Create `catalog-info.yaml` per chart/service and `docs/BACKSTAGE.md` explaining how to register them.

## P6-T2 Cost guide
Write `docs/COST.md`: node sizes, spot pools, stopping the cluster (`az aks stop`), destroy checklist.

## P6-T3 [HIGH-MODEL] Final review
Run `prompts/review-prompt.md` with focus on security and cost safety.

## P6-T4 AI Ops Agent chart
Only after project 05 has a root Dockerfile. Create `charts/ai-ops-agent` (port 8080, probes `GET /api/health`, env `PROMETHEUS_URL` and `LOKI_URL` pointing at the in-cluster monitoring services, `LLM_PROVIDER=fake` in local values, a ServiceAccount with a read-only ClusterRole for pods, events and deployments used by the Kubernetes MCP server, Ingress host `agent.localtest.me`). Add it to the ApplicationSet. Lint.
