# Backstage catalog registration

The platform publishes Backstage catalog descriptors so the workloads appear in a developer portal.

| File | Entities |
|------|----------|
| [catalog-info.yaml](../catalog-info.yaml) | `System` `gitops-aks-platform` and a `Location` that imports the component files |
| [charts/cicd-visualizer/catalog-info.yaml](../charts/cicd-visualizer/catalog-info.yaml) | `Component` `cicd-visualizer` and `Resource` `cicd-visualizer-postgresql` |
| [charts/copilot/catalog-info.yaml](../charts/copilot/catalog-info.yaml) | `Component` `copilot` |

## Prerequisites
- A Backstage instance with the GitHub integration and the Kubernetes plugin.
- A group `platform-team` in the catalog (all entities use `group:default/platform-team` as owner).
- The Kubernetes plugin cluster configured for the AKS or kind cluster that runs Argo CD.

## Replace placeholders before registering
- `bearboy123/cicd-pipeline-visualizer` and `bearboy123/ai-knowledge-copilot` in the chart files must be the GitHub slugs of projects 01 and 07.
- Replace `bearboy123/gitops-aks-platform` in the registration URL below with the platform repository slug.

## Register the platform
1. In Backstage, open **Create** and choose **Register existing component**.
2. Enter the URL of the platform repository root file, for example `https://github.com/bearboy123/gitops-aks-platform/blob/main/04-gitops-aks-platform/catalog-info.yaml`.
3. Select **Analyze** and then **Import**.

The `Location` entity imports both component files. Backstage then lists `cicd-visualizer`, `copilot`, and the `cicd-visualizer-postgresql` resource under the `gitops-aks-platform` system.

## Kubernetes links
Each component carries `backstage.io/kubernetes-label-selector`:
- `app.kubernetes.io/name=cicd-visualizer`
- `app.kubernetes.io/name=copilot`

These match the labels rendered by the charts. Pods appear in the Kubernetes tab only if the plugin can reach the cluster. Argo CD keeps the workloads in sync; Backstage does not deploy them.

## Validate
- Confirm the YAML parses and that each `dependsOn` and `system` reference resolves in the catalog after import.
- Backstage's own catalog validator (`npx @backstage/cli repo lint` or the import preview) was not run here; run it against a live instance before relying on the links.
