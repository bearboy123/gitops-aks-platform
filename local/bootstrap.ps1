$ErrorActionPreference = 'Stop'
# Creates the local kind cluster and installs ingress-nginx and Argo CD.
Set-Location $PSScriptRoot

$cluster = 'gitops-local'

$clusters = kind get clusters
if ($LASTEXITCODE) { exit $LASTEXITCODE }
if ($clusters -notcontains $cluster) {
  kind create cluster --config kind-config.yaml --name $cluster
  if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
kubectl config use-context "kind-$cluster"
if ($LASTEXITCODE) { exit $LASTEXITCODE }

helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update
if ($LASTEXITCODE) { exit $LASTEXITCODE }

# kind provider values: run on the control-plane node that has the host port mappings.
helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx `
  --namespace ingress-nginx --create-namespace `
  --set controller.hostPort.enabled=true `
  --set controller.service.type=NodePort `
  --set 'controller.nodeSelector.ingress-ready=true' `
  --set 'controller.tolerations[0].key=node-role.kubernetes.io/control-plane' `
  --set 'controller.tolerations[0].operator=Equal' `
  --set 'controller.tolerations[0].effect=NoSchedule' `
  --wait
if ($LASTEXITCODE) { exit $LASTEXITCODE }

helm upgrade --install argocd argo/argo-cd --namespace argocd --create-namespace --wait
if ($LASTEXITCODE) { exit $LASTEXITCODE }

kubectl wait --namespace ingress-nginx --for=condition=ready pod --selector=app.kubernetes.io/component=controller --timeout=180s
if ($LASTEXITCODE) { exit $LASTEXITCODE }
kubectl wait --namespace argocd --for=condition=available deployment --all --timeout=300s
if ($LASTEXITCODE) { exit $LASTEXITCODE }

Write-Host "Cluster $cluster is ready. Argo CD: kubectl port-forward -n argocd svc/argocd-server 8080:443"
