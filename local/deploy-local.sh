#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

resolve_project_dir() {
  local path="$1"
  if [[ "$path" != /* ]]; then
    path="$PROJECT_ROOT/$path"
  fi
  (cd "$path" && pwd)
}

require_command() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "Required command not found: $1" >&2
    exit 1
  }
}

for command in docker kind kubectl curl; do
  require_command "$command"
done

CICD_DIR="$(resolve_project_dir "${CICD_DIR:-../01-cicd-pipeline-visualizer}")"
COPILOT_DIR="$(resolve_project_dir "${COPILOT_DIR:-../07-ai-knowledge-copilot}")"

for directory in "$CICD_DIR" "$COPILOT_DIR"; do
  if [[ ! -f "$directory/Dockerfile" ]]; then
    echo "Root Dockerfile not found in $directory" >&2
    exit 1
  fi
done

if grep -q 'OWNER/REPOSITORY' "$PROJECT_ROOT/gitops/root-app.yaml" \
  || grep -q 'OWNER/REPOSITORY' "$PROJECT_ROOT/gitops/applicationset.yaml" \
  || grep -q 'OWNER/REPOSITORY' "$PROJECT_ROOT/gitops/apps/monitoring.yaml" \
  || grep -q 'OWNER/REPOSITORY' "$PROJECT_ROOT/local/applicationset-local.yaml"; then
  echo "Replace OWNER/REPOSITORY in the root app and all ApplicationSet manifests before deploying." >&2
  exit 1
fi

docker build --file "$CICD_DIR/Dockerfile" --tag cicd-visualizer:local "$CICD_DIR"
docker build --file "$COPILOT_DIR/Dockerfile" --tag ai-knowledge-copilot:local "$COPILOT_DIR"
kind load docker-image cicd-visualizer:local --name gitops-local
kind load docker-image ai-knowledge-copilot:local --name gitops-local

kubectl config use-context kind-gitops-local
kubectl apply --filename "$PROJECT_ROOT/gitops/root-app.yaml"
kubectl apply --filename "$PROJECT_ROOT/local/applicationset-local.yaml"

wait_for_deployment() {
  local namespace="$1"
  local deployment="$2"
  local attempt

  for attempt in {1..60}; do
    if kubectl get "deployment/$deployment" --namespace "$namespace" >/dev/null 2>&1; then
      kubectl rollout status "deployment/$deployment" --namespace "$namespace" --timeout=300s
      return
    fi
    sleep 5
  done

  echo "Deployment did not appear: $namespace/$deployment" >&2
  return 1
}

wait_for_deployment local-cicd-visualizer local-cicd-visualizer-cicd-visualizer
wait_for_deployment local-copilot local-copilot-copilot

curl --fail --silent --show-error --retry 30 --retry-connrefused --retry-delay 2 --max-time 5 http://cicd.localtest.me/api/health
curl --fail --silent --show-error --retry 30 --retry-connrefused --retry-delay 2 --max-time 5 http://copilot.localtest.me/api/health
printf '\nLocal application health checks passed.\n'