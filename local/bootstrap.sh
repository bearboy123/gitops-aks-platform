#!/usr/bin/env bash
# Creates the local kind cluster and installs ingress-nginx and Argo CD.
set -euo pipefail
cd "$(dirname "$0")"

CLUSTER=gitops-local

if ! kind get clusters | grep -qx "$CLUSTER"; then
  kind create cluster --config kind-config.yaml --name "$CLUSTER"
fi
kubectl config use-context "kind-$CLUSTER"

helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update

# kind provider values: run on the control-plane node that has the host port mappings.
helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx \
  --namespace ingress-nginx --create-namespace \
  --set controller.hostPort.enabled=true \
  --set controller.service.type=NodePort \
  --set controller.nodeSelector."ingress-ready"=true \
  --set controller.tolerations[0].key=node-role.kubernetes.io/control-plane \
  --set controller.tolerations[0].operator=Equal \
  --set controller.tolerations[0].effect=NoSchedule \
  --wait

helm upgrade --install argocd argo/argo-cd \
  --namespace argocd --create-namespace \
  --wait

kubectl wait --namespace ingress-nginx --for=condition=ready pod \
  --selector=app.kubernetes.io/component=controller --timeout=180s
kubectl wait --namespace argocd --for=condition=available deployment --all --timeout=300s

echo "Cluster $CLUSTER is ready. Argo CD: kubectl port-forward -n argocd svc/argocd-server 8080:443"
