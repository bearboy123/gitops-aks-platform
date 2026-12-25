# Architecture: GitOps AKS Platform

```mermaid
flowchart LR
  Dev[Developer] -->|PR| GH[GitHub repo]
  GH -->|Actions OIDC| ACR[(ACR)]
  GH -->|Terraform plan| TF[Terraform]
  TF --> DevAKS[AKS dev]
  TF --> ProdAKS[AKS prod]
  Argo[Argo CD control plane] -->|pulls| GH
  Argo -->|environment-labeled targets| DevAKS
  Argo -->|environment-labeled targets| ProdAKS
  DevAKS --> DevApps[dev workload charts]
  ProdAKS --> ProdApps[prod workload charts]
  DevApps --> DevObs[dev Prometheus/Grafana]
  ProdApps --> ProdObs[prod Prometheus/Grafana]
  DevAKS -. optional integration .-> KV[(Key Vault)]
  ProdAKS -. optional integration .-> KV
  DevAKS --> LA[Log Analytics]
  ProdAKS --> LA
```

## Principles
- **Everything in Git:** infra by Terraform, workloads by Helm, delivery by Argo CD (pull-based).
- **No long-lived secrets:** GitHub OIDC is used for CI; pod Workload Identity and Key Vault integration require explicit environment configuration.
- **Two environments** (`dev`, `prod`) use separate AKS clusters and Argo cluster labels. Workload chart values are currently shared.
- **Local parity:** the same charts and Argo apps run on `kind`.

## Design decisions
- **ADR-1 App-of-apps + ApplicationSet:** one bootstrap, scalable to more apps/envs.
- **ADR-2 Modules small and typed:** easy for agents to edit one at a time.
- **ADR-3 KEDA on request rate:** scale the copilot by demand (Prometheus metric), not CPU.
- **ADR-4 Agents never apply:** `plan` only in CI; apply is manual to protect cost and safety.
- **ADR-5 Signed images + policy:** supply chain integrity.

## Key Vault secrets with Workload Identity
The root app installs `gitops/apps/secrets.yaml`, whose ApplicationSet deploys Azure Key Vault Provider `1.8.2` and its bundled Secrets Store CSI Driver to each labeled target cluster. The driver has Kubernetes Secret sync enabled and requests tokens for `api://AzureADTokenExchange`. The AKS cluster must have its OIDC issuer and Workload Identity enabled.

For each workload/environment deployment, create or select a user-assigned managed identity, grant it the `Key Vault Secrets User` role on the vault, and add a federated identity credential with:
- issuer: the AKS OIDC issuer URL from Terraform output `oidc_issuer_url`
- subject: `system:serviceaccount:<release-namespace>:<rendered-service-account-name>`
- audience: `api://AzureADTokenExchange`

The charts render a dedicated ServiceAccount annotated with the identity client ID and a pod label `azure.workload.identity/use: "true"`. The `SecretProviderClass` uses the same client ID, vault name, and tenant ID. Set `secrets.keyVault.enabled: true`, `clientId`, `vaultName`, and `tenantId` in the Azure environment's Helm values. These identifiers are configuration, not credentials. The app pods must mount the CSI volume; this also causes the driver to sync the configured objects into the Kubernetes Secret consumed by the chart's environment variables.

Copilot's `SecretProviderClass` maps the Key Vault objects configured under `secrets.keyVault.objects` to all keys in `secrets.keys`, including `AZURE_OPENAI_KEY` and `AZURE_SEARCH_KEY`. The visualizer maps `database-url` and `github-token` to `DATABASE_URL` and `GITHUB_TOKEN`, plus `postgres-password` and `password` for the bundled PostgreSQL chart. Seed Key Vault with these named secrets before syncing the workloads. A CSI-synced Kubernetes Secret is created only after a pod mounts the provider; deleting all consuming pods also allows that Kubernetes Secret to be garbage-collected. Rotated Secret values do not update existing container environment variables, so roll out the Deployment after rotation.

The local profile keeps `secrets.keyVault.enabled: false`; Copilot uses its local fake-provider Secret and no Azure identity is needed. Never put secret values in Helm values or Git.

## Failure and recovery
Cluster lost: recreate with Terraform, Argo re-syncs from Git. Bad release: revert the Git commit. State lock issues: documented in USER_GUIDE.
