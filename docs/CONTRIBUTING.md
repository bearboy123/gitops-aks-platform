# How to work with this repo (GitOps AKS Platform)

## Setup on any machine
1. Install Git and Docker (required). Then EITHER open in VS Code -> "Reopen in Container" (zero install),
   OR install the toolchain listed in README.md.
2. Copy `.env.example` to `.env` (Next.js project 01: `.env.local`).
3. Run `scripts/build.ps1` (Windows) or `scripts/build.sh` (Linux/macOS/WSL). `make build` also works.
4. Run tests: `scripts/test.ps1` or `scripts/test.sh`.

## Daily workflow (human + coding agent)
1. Open `PROGRESS.md` and find the current task id (for example P2-T3).
2. Open `prompts/tasks.md` and paste that task's prompt after `prompts/00-system-prompt.md` into the agent.
3. Agent writes the test first, implements, runs the test script, shows the output.
4. You review the diff. If tests fail twice, use `prompts/debug-prompt.md`.
5. Agent ticks the task in `PROGRESS.md`. Commit.
6. Tasks marked [HIGH-MODEL] in the plan should use a stronger model. After each phase, run `prompts/review-prompt.md` once with a strong model.

## Terraform quality checks
From the repository root, initialize the infrastructure without configuring the remote backend, then run the native variable test and TFLint:
```powershell
Set-Location infra
terraform init -backend=false
terraform test
tflint --init
tflint
```
The test uses a mocked Azure provider and verifies that an unsupported `environment` value fails validation; it does not create Azure resources.

## Container image publishing
The `images.yml` workflow scans on pull requests with read-only permissions. On changes to the workflow on `main` or a manual dispatch from `main`, it publishes the already-scanned image archives to ACR, signs each pushed digest with keyless Cosign, then opens a pull request updating the chart image repository and tag. Projects 01 and 07 are separate repositories, so manually dispatch this workflow from `main` after merging an app release; merging the chart tag PR does not trigger another image publish.

Configure these GitHub repository **variables** (not secrets):
- `CICD_VISUALIZER_REPOSITORY`: `owner/repository` for project 01; the source repository must be readable by the workflow.
- `COPILOT_REPOSITORY`: `owner/repository` for project 07; the source repository must be readable by the workflow.
- `ACR_NAME`: the Azure Container Registry name, without `.azurecr.io`.
- `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, and `AZURE_SUBSCRIPTION_ID`: identifiers for a workload identity-enabled service principal.

Grant that identity the `AcrPush` role scoped to the registry and configure a GitHub OIDC federated credential with audience `api://AzureADTokenExchange` and subject `repo:<OWNER>/<PLATFORM_REPOSITORY>:ref:refs/heads/main`. The image publisher job alone has `id-token: write`; do not add a client secret or grant Azure permissions to pull-request jobs.

## Rules
- Branch names: `feat/<task-id>-short-name`, `fix/...`, `docs/...`.
- Commit style: Conventional Commits (`feat: add booking endpoint`).
- One task = one commit = at most about 150 lines of change.
- Never commit secrets. Only `.env.example` is committed.
- Definition of done: build passes, lint passes, tests pass, docs updated, PROGRESS.md ticked.

## Adding a new component
Create it under the folder named in docs/ARCHITECTURE.md, add a unit test, add it to docker-compose.yml, add a line to the architecture doc.