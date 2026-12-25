$ErrorActionPreference = 'Stop'
$envf = Join-Path $PSScriptRoot '..\..\tools\env.ps1'; if (Test-Path $envf) { . $envf }
Set-Location (Join-Path $PSScriptRoot '..')
terraform -chdir=infra fmt -check -recursive
if ($LASTEXITCODE) { exit $LASTEXITCODE }
