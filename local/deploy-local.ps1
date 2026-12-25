$ErrorActionPreference = 'Stop'

$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

function Resolve-ProjectDir {
    param([string]$Path)

    if (-not [System.IO.Path]::IsPathRooted($Path)) {
        $Path = Join-Path $ProjectRoot $Path
    }
    return (Resolve-Path $Path).Path
}

function Invoke-Checked {
    param(
        [string]$Command,
        [string[]]$Arguments
    )

    & $Command @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Command failed with exit code $LASTEXITCODE"
    }
}

foreach ($Command in @('docker', 'kind', 'kubectl', 'curl.exe')) {
    if (-not (Get-Command $Command -ErrorAction SilentlyContinue)) {
        throw "Required command not found: $Command"
    }
}

$CicdPath = if ($env:CICD_DIR) { $env:CICD_DIR } else { '..\01-cicd-pipeline-visualizer' }
$CopilotPath = if ($env:COPILOT_DIR) { $env:COPILOT_DIR } else { '..\07-ai-knowledge-copilot' }
$CicdDir = Resolve-ProjectDir $CicdPath
$CopilotDir = Resolve-ProjectDir $CopilotPath

foreach ($Directory in @($CicdDir, $CopilotDir)) {
    if (-not (Test-Path (Join-Path $Directory 'Dockerfile'))) {
        throw "Root Dockerfile not found in $Directory"
    }
}

$RootApp = Join-Path $ProjectRoot 'gitops/root-app.yaml'
$ApplicationSet = Join-Path $ProjectRoot 'gitops/applicationset.yaml'
$MonitoringApplicationSet = Join-Path $ProjectRoot 'gitops/apps/monitoring.yaml'
$LocalApplicationSet = Join-Path $ProjectRoot 'local/applicationset-local.yaml'
if ((Select-String -Path $RootApp -Pattern 'OWNER/REPOSITORY' -Quiet) -or
    (Select-String -Path $ApplicationSet -Pattern 'OWNER/REPOSITORY' -Quiet) -or
    (Select-String -Path $MonitoringApplicationSet -Pattern 'OWNER/REPOSITORY' -Quiet) -or
    (Select-String -Path $LocalApplicationSet -Pattern 'OWNER/REPOSITORY' -Quiet)) {
    throw 'Replace OWNER/REPOSITORY in the root app and all ApplicationSet manifests before deploying.'
}

Invoke-Checked docker @('build', '--file', (Join-Path $CicdDir 'Dockerfile'), '--tag', 'cicd-visualizer:local', $CicdDir)
Invoke-Checked docker @('build', '--file', (Join-Path $CopilotDir 'Dockerfile'), '--tag', 'ai-knowledge-copilot:local', $CopilotDir)
Invoke-Checked kind @('load', 'docker-image', 'cicd-visualizer:local', '--name', 'gitops-local')
Invoke-Checked kind @('load', 'docker-image', 'ai-knowledge-copilot:local', '--name', 'gitops-local')
Invoke-Checked kubectl @('config', 'use-context', 'kind-gitops-local')
Invoke-Checked kubectl @('apply', '--filename', $RootApp)
Invoke-Checked kubectl @('apply', '--filename', $LocalApplicationSet)

function Wait-ForDeployment {
    param(
        [string]$Namespace,
        [string]$Deployment
    )

    for ($Attempt = 0; $Attempt -lt 60; $Attempt++) {
        & kubectl get "deployment/$Deployment" --namespace $Namespace *> $null
        if ($LASTEXITCODE -eq 0) {
            Invoke-Checked kubectl @('rollout', 'status', "deployment/$Deployment", '--namespace', $Namespace, '--timeout=300s')
            return
        }
        Start-Sleep -Seconds 5
    }
    throw "Deployment did not appear: $Namespace/$Deployment"
}

Wait-ForDeployment 'local-cicd-visualizer' 'local-cicd-visualizer-cicd-visualizer'
Wait-ForDeployment 'local-copilot' 'local-copilot-copilot'

Invoke-Checked 'curl.exe' @('--fail', '--silent', '--show-error', '--retry', '30', '--retry-connrefused', '--retry-delay', '2', '--max-time', '5', 'http://cicd.localtest.me/api/health')
Invoke-Checked 'curl.exe' @('--fail', '--silent', '--show-error', '--retry', '30', '--retry-connrefused', '--retry-delay', '2', '--max-time', '5', 'http://copilot.localtest.me/api/health')
Write-Host "`nLocal application health checks passed."