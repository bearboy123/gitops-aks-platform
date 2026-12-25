$ErrorActionPreference = 'Stop'
$envf = Join-Path $PSScriptRoot '..\..\tools\env.ps1'; if (Test-Path $envf) { . $envf }
Set-Location (Join-Path $PSScriptRoot '..')
terraform -chdir=infra fmt -check -recursive; if ($LASTEXITCODE) { exit $LASTEXITCODE }
if (Test-Path charts) {
	Get-ChildItem charts -Directory | ForEach-Object {
		helm dependency build $_.FullName
		if ($LASTEXITCODE) { exit $LASTEXITCODE }
		helm lint $_.FullName
		if ($LASTEXITCODE) { exit $LASTEXITCODE }
		helm template test $_.FullName > $null
		if ($LASTEXITCODE) { exit $LASTEXITCODE }
	}
}
if ($LASTEXITCODE) { exit $LASTEXITCODE }
