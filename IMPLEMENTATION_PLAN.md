# Implementation Plan: GitOps AKS Platform

Layout: `infra/` (root module), `infra/modules/{network,aks,acr,keyvault,monitoring}`, `charts/{cicd-visualizer,copilot}` (later `ai-ops-agent`; `telemetry` optional), `gitops/` (Argo CD app-of-apps), `local/` (kind config and bootstrap), `.github/workflows/`.
Cost rule: nothing is applied to Azure by an agent. Agents only write and validate code; the human runs `terraform apply`.
Model rule: untagged tasks are written for a low-cost model. Only tasks tagged `[HIGH-MODEL]` need a strong model.
Workloads: project 01 (CI/CD Pipeline Visualizer, Next.js + Postgres) and project 07 (AI Knowledge Copilot, FastAPI + React). Project 05 (AI Ops Agent) is added in Phase 6 once it has a container image. Project 03 is optional.

## Demo checkpoints (the "UI" here is Argo CD, Grafana and the deployed apps)
| After | Run | You should see |
|-------|-----|----------------|
| Phase 1 | `make local-up`, port-forward argocd | Argo CD UI with a synced demo app (podinfo) reachable at http://podinfo.localtest.me |
| Phase 2 | `scripts/build` | `terraform validate` green; plan reviewed manually (optional apply) |
| Phase 3 | `helm template` / install into kind | Charts render; pods running in kind |
| Phase 4 | `local/deploy-local` | Project 01 UI at http://cicd.localtest.me and project 07 chat UI at http://copilot.localtest.me via ingress; Grafana dashboards |
| Phase 5 | open a PR | CI shows plan/validate and image scan results |

## Phase 1: Skeleton and local cluster
- P1-T1 Root module `infra/` with `versions.tf`, `variables.tf`, `main.tf` (empty module calls), `outputs.tf`; `terraform validate` passes with `-backend=false`.
- P1-T2 `local/kind-config.yaml` and `local/bootstrap.ps1|sh` creating a kind cluster and installing ingress-nginx and Argo CD via Helm. Add Makefile targets `local-up`, `local-down` (edit `tools/bootstrap-common.ps1` extras if needed).
- P1-T3 First visible GitOps loop: `gitops/demo/podinfo-app.yaml` Argo Application (podinfo Helm chart, ingress `podinfo.localtest.me`). Change a value in Git -> Argo syncs -> page changes.

## Phase 2: Terraform modules
- P2-T1 `modules/network`: resource group, vnet, subnets, NSG. Variables typed with validation.
- P2-T2 [HIGH-MODEL] `modules/aks`: cluster with system node pool (autoscale 1-3), user pool, OIDC issuer, workload identity, Azure CNI overlay, Entra RBAC.
- P2-T3 `modules/acr`: registry, AcrPull role assignment to the kubelet identity.
- P2-T4 `modules/keyvault`: vault with RBAC authorisation and a role for the workload identity.
- P2-T5 `modules/monitoring`: Log Analytics workspace, container insights association.
- P2-T6 Remote state example `infra/backend.example.hcl` (storage account) and `environments/dev.tfvars`, `prod.tfvars`.
- P2-T7 tflint config and `terraform test` (native tests with mock providers) for variable validation.

## Phase 3: Helm charts
- P3-T1 `charts/cicd-visualizer`: Deployment/Service/Ingress for project 01 (port 3000, `/api/health` probes), Postgres via the Bitnami chart as a dependency (disabled in prod values), migration as an init ConfigMap, values per environment, PodDisruptionBudget. `helm lint` + `helm template` tests.
- P3-T2 `charts/copilot`: same pattern for project 07 (port 8080, PersistentVolumeClaim or emptyDir for the local index, Azure settings from a Secret).
- P3-T3 KEDA `ScaledObject` for the copilot on request rate (Prometheus trigger), min 1, max 5, guarded by `keda.enabled`.
- P3-T4 NetworkPolicies (default deny, allow needed paths) and securityContext (non-root, read-only fs).

## Phase 4: GitOps
- P4-T1 [HIGH-MODEL] Argo CD app-of-apps in `gitops/`: projects, `ApplicationSet` for dev/prod, automated sync with prune and self-heal.
- P4-T2 kube-prometheus-stack Application with values; Grafana dashboards for the services.
- P4-T3 Secrets Store CSI driver Application using Key Vault via workload identity (GitHub token for project 01, Azure OpenAI and AI Search keys for project 07); docs + manifests.
- P4-T4 Local end-to-end: `local/deploy-local.ps1|sh` builds images of projects 01 and 07 (paths via env `CICD_DIR`, `COPILOT_DIR`), `kind load docker-image`, applies `gitops/root-app.yaml` with `values-local.yaml` (in-cluster Postgres, fake AI providers), then smoke-tests both UIs and `/api/health` through ingress.

## Phase 5: CI/CD and supply chain
- P5-T1 Workflow `terraform.yml`: fmt, validate, tflint, plan on PR (plan output as comment, no apply).
- P5-T2 [HIGH-MODEL] Workflow `images.yml`: build, Trivy scan (fail on HIGH), cosign keyless sign, push to ACR via OIDC federated credential, update image tag in Git (PR).
- P5-T3 Kyverno or Azure Policy manifest verifying signed images (documented, optional).

## Phase 6: Developer portal (optional) and release
- P6-T1 Backstage `catalog-info.yaml` files for each service and `docs/BACKSTAGE.md`.
- P6-T2 Cost guide `docs/COST.md` (node sizes, auto-shutdown, destroy checklist).
- P6-T3 [HIGH-MODEL] Security and architecture review with `prompts/review-prompt.md`; README with diagrams.
- P6-T4 `charts/ai-ops-agent` for project 05 (after its Phase 6 container exists): Prometheus/Loki URLs pointing at the in-cluster monitoring stack, read-only RBAC for the Kubernetes MCP server.
