# GitOps AKS Platform

Infrastructure and delivery platform: Terraform provisions AKS, ACR, and Log Analytics on Azure; Argo CD deploys Helm charts from Git; CI scans and signs images. The charts include opt-in Key Vault integration and KEDA, but both are disabled by default; configure workload identities and per-environment Helm values before enabling them. Deploys project 01 (CI/CD Pipeline Visualizer) and project 07 (AI Knowledge Copilot), then project 05 (AI Ops Agent). A free local mode uses `kind`.

## Stack (pinned)
Terraform 1.7 (azurerm 3.x), AKS Kubernetes 1.36 (pinned in environment tfvars; confirm regional availability), Helm 3.14, Argo CD 2.10, KEDA 2.13, kube-prometheus-stack, Trivy, cosign, Backstage (optional phase), kind 0.22, tflint.

## Quick start (local, free)
```
scripts/build.ps1     # terraform validate
scripts/test.ps1      # fmt check + helm lint
make local-up         # kind cluster + Argo CD (see docs/USER_GUIDE.md)
```
Azure mode needs `az login` and a subscription; always run `terraform plan` first and `terraform destroy` when finished to avoid cost.

## Deployment flow
```mermaid
flowchart LR
	Dev[Developer] -->|pull request| Repo[GitHub repository]
	Repo -->|scan, publish, sign| ACR[(Azure Container Registry)]
	Repo -->|GitOps manifests| Argo[Argo CD control plane]
	TF[Terraform environment] --> DevAKS[AKS dev]
	TF --> ProdAKS[AKS prod]
	Argo -->|label-selected cluster targets| Apps[environment namespaces]
	ACR --> Apps
	Apps --> Obs[Prometheus and Grafana]
```

The shared ApplicationSet targets only Argo CD clusters labeled `gitops-aks-platform=true` and `environment=dev|prod`. Register and label each destination cluster before syncing; the local kind cluster remains unlabeled and is handled by its separate local ApplicationSet.

## Docs
[Architecture](docs/ARCHITECTURE.md) | [User guide](docs/USER_GUIDE.md) | [Working with the repo](docs/CONTRIBUTING.md) | [Plan](IMPLEMENTATION_PLAN.md) | [Progress](PROGRESS.md) | [Prompts](prompts/)
