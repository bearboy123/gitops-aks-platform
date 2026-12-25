$ErrorActionPreference = 'Stop'
$envf = Join-Path $PSScriptRoot '..\..\tools\env.ps1'; if (Test-Path $envf) { . $envf }
Set-Location (Join-Path $PSScriptRoot '..')
terraform -chdir=infra init -backend=false; terraform -chdir=infra validate
if ($LASTEXITCODE) { exit $LASTEXITCODE }
