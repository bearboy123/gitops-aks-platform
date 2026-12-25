#!/usr/bin/env bash
set -euo pipefail
[ -f "$(dirname "$0")/../../tools/env.sh" ] && . "$(dirname "$0")/../../tools/env.sh" || true
cd "$(dirname "$0")/.."
terraform -chdir=infra fmt -check -recursive && for c in charts/*/; do if [ -d "$c" ]; then helm dependency build "$c" && helm lint "$c" && helm template test "$c" >/dev/null; fi; done
