# Cost guide

This guide describes what the Azure deployment in [infra](../infra) bills for, how the node pool is sized, and how to stop or destroy an environment. Figures come from the Terraform and Helm files in this repository. No prices are listed: check the Azure pricing calculator for `westeurope` before you apply.

## What is billed

| Resource | Source | Billing driver | Notes |
|---|---|---|---|
| AKS node VMs (system pool) | [modules/aks](../infra/modules/aks/main.tf) | VM hours, autoscale 1 to 3 nodes | Largest cost. Stops with `az aks stop`. |
| AKS control plane | [modules/aks](../infra/modules/aks/main.tf) | Tier is not set in the module, so the provider default applies | Confirm the tier in the portal. |
| PostgreSQL volume | `cicd-visualizer` chart, Bitnami subchart with `primary.persistence.enabled: true` | Managed disk size and type | Kept while the cluster is stopped. Size uses the chart default unless overridden. |
| Log Analytics workspace | [modules/monitoring](../infra/modules/monitoring/main.tf) | Ingested GB and retention (30 days) | Container logs and metrics arrive through `oms_agent`. |
| Azure Container Registry (Basic) | [modules/acr](../infra/modules/acr/main.tf) | Registry tier and stored images | Billed while the cluster is stopped. Removed by `terraform destroy`. |
| Virtual network | [modules/network](../infra/modules/network) | None for the VNet itself | Terraform creates no NAT gateway or public IP. |
| Prometheus | [gitops/values/monitoring.yaml](../gitops/values/monitoring.yaml) | Node CPU and memory | One replica, 7 day retention, no persistent volume, so metrics reset when the pod restarts. |

The Key Vault module exists in [modules/keyvault](../infra/modules/keyvault), but [infra/main.tf](../infra/main.tf) does not call it. It adds no cost until it is wired in.

## Node sizes

- Both environments use the module default `node_vm_size` of `Standard_D2s_v5` (2 vCPU, 8 GiB). Neither [dev.tfvars](../infra/environments/dev.tfvars) nor [prod.tfvars](../infra/environments/prod.tfvars) overrides it.
- The system pool autoscales between 1 and 3 nodes. These bounds are fixed in the module and are the same for both environments.
- There is one pool, so system and application pods share the same nodes.

Base resource requests and limits that drive node count:

| Workload | Replicas | CPU request / limit | Memory request / limit |
|---|---|---|---|
| `cicd-visualizer` | 2 | 100m / 500m | 128Mi / 512Mi |
| `copilot` | 2 | 100m / 1 | 256Mi / 1Gi |
| Prometheus | 1 | 200m / 1 | 512Mi / 1Gi |

The Copilot KEDA ScaledObject is disabled in [values.yaml](../charts/copilot/values.yaml), so Copilot stays at 2 replicas. When enabled, it scales between 1 and 5.

Known gap: dev and prod share one values file. The [ApplicationSet](../gitops/applicationset.yaml) routes each environment to a separate labeled AKS cluster, but both receive the same chart defaults. This means:

- PostgreSQL is enabled in both. The plan expected it disabled in prod, but no prod values exist yet.
- KEDA is off in both.
- Workload chart settings such as PostgreSQL and KEDA are not environment-specific yet.
- A single Argo CD control plane must remain available to reconcile both targets. If it runs on the dev cluster, stopping dev also pauses GitOps reconciliation for prod; use a separate management control plane for production.

## Spot pools

Not implemented. The AKS module creates one regular (on-demand) system pool. Azure does not allow a system pool to use Spot, so Spot capacity would need a separate user pool. If you add one later:

- Use `priority = "Spot"`, `eviction_policy = "Delete"`, and `spot_max_price = -1` on an `azurerm_kubernetes_cluster_node_pool` resource.
- Schedule only interruptible workloads there. Spot nodes can be evicted with little notice, so the workloads need enough replicas and PodDisruptionBudgets to keep serving.
- Keep PostgreSQL, Prometheus, and the system pool on regular nodes.

## Stopping the cluster

`az aks stop` stops the control plane and node VMs, so node compute stops billing. Nothing runs while the cluster is stopped. Stop is manual; this repository does not schedule it.

```powershell
az aks stop --resource-group rg-gitops-aks-dev --name aks-gitops-aks-dev
az aks start --resource-group rg-gitops-aks-dev --name aks-gitops-aks-dev
```

For prod, use `rg-gitops-aks-prod` and `aks-gitops-aks-prod`.

Still billed while stopped:

- The ACR registry and its stored images.
- Managed disks, including the PostgreSQL volume.
- The Terraform remote state storage account, which Terraform does not manage here.
- Log Analytics retention for existing data. New ingestion stops when no logs arrive.
- Any public IP or load balancer that the cluster created.

Stop does not delete the cluster or its Kubernetes objects. Pod-level `emptyDir` data, such as Copilot's `/app/data`, is lost when pods restart on start, so do not rely on stop and start for backups.

After `az aks start`, get credentials with `az aks get-credentials` and confirm nodes are `Ready`. Then confirm the Argo CD applications are `Synced` and `Healthy`.

## Destroy checklist

Run from [infra](../infra) with the backend initialized as described in the [User Guide](USER_GUIDE.md).

- [ ] Confirm the subscription with `az account show --query name -o tsv`, and confirm the target environment is `dev` or `prod`.
- [ ] Export any data you need. The PostgreSQL volume and the ACR images are removed with the environment.
- [ ] Remove LoadBalancer Services and ingress controllers from the cluster (`kubectl get svc -A --field-selector spec.type=LoadBalancer`), so the public IP and load balancer are not left behind.
- [ ] Run `terraform destroy -var-file=environments/dev.tfvars` (or `prod.tfvars`). Review the plan before you confirm.
- [ ] Confirm the resource group is gone with `az group exists --name rg-gitops-aks-dev` (expect `false`). Also check that the AKS node resource group (named `MC_<resource group>_<cluster>_<region>`) has been removed.
- [ ] Keep the remote state storage account and `tfstate` container if you need the state history. Delete them manually only when you retire the environment.
- [ ] If a Key Vault has been added to the root configuration, note that the module sets 7 day soft delete and does not enable purge protection. The vault name stays reserved until it is purged.
- [ ] Confirm the Log Analytics workspace is gone. Azure may keep a deleted workspace for a short time.
- [ ] Remove the GitHub OIDC federated credential and repository variables only when you retire the whole platform. They are not per environment.
- [ ] Check Cost Management for the resource group a day or two later.

## Validation

Static review only. Terraform, Azure CLI, and pricing checks were not run in this environment. Confirm the commands and figures against a live environment before you rely on them.
