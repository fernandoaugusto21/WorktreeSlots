#Requires -Version 7
<#
.SYNOPSIS
    Monta o pacote de uma release: WorktreeSlots-<versão>.zip, SHA256SUMS.txt e as notas tiradas do CHANGELOG.
.DESCRIPTION
    O zip tem uma pasta raiz de nome fixo, WorktreeSlots-<versão>/, com tools/wt/ (motor e profiles/exemplo.ps1),
    tests/, docs/, README.md, CHANGELOG.md e LICENSE. Recusa se a versão pedida não for a de $script:WtEngineVersion
    no WtCommon.ps1 ou se o CHANGELOG não tiver a seção [<versão>].
.EXAMPLE
    pwsh build/New-WtPackage.ps1 -Version 0.2.0 -OutDir dist
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [Parameter(Mandatory)][ValidatePattern('^\d+\.\d+\.\d+$')][string]$Version,
    [Parameter(Mandatory)][string]$OutDir
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent

$engine = [regex]::Match((Get-Content (Join-Path $root 'tools/wt/WtCommon.ps1') -Raw), "WtEngineVersion = '([^']+)'").Groups[1].Value
if ($engine -ne $Version) { throw "Versão pedida ($Version) difere da do motor em WtCommon.ps1 ($engine)." }

# Notas: da linha "## [<versão>]" até o próximo "## [".
$lines = Get-Content (Join-Path $root 'CHANGELOG.md')
$start = [array]::FindIndex([string[]]$lines, [Predicate[string]] { param($l) $l -match "^## \[$([regex]::Escape($Version))\]" })
if ($start -lt 0) { throw "CHANGELOG.md sem a seção [$Version]." }
$end = $lines.Count
for ($i = $start + 1; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^## \[') { $end = $i; break } }
$notes = ($lines[($start + 1)..($end - 1)] -join "`n").Trim()

$name = "WorktreeSlots-$Version"
$OutDir = [IO.Path]::GetFullPath($OutDir)
$stage = Join-Path $OutDir 'stage'
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
$pkg = Join-Path $stage $name
New-Item -ItemType Directory -Force (Join-Path $pkg 'tools') | Out-Null
Copy-Item (Join-Path $root 'tools/wt') (Join-Path $pkg 'tools/wt') -Recurse
foreach ($d in 'tests', 'docs') { Copy-Item (Join-Path $root $d) (Join-Path $pkg $d) -Recurse }
foreach ($f in 'README.md', 'CHANGELOG.md', 'LICENSE') { Copy-Item (Join-Path $root $f) $pkg }
# Só o perfil de exemplo vai no pacote: perfis reais de quem monta nunca.
Get-ChildItem (Join-Path $pkg 'tools/wt/profiles') -File | Where-Object Name -ne 'exemplo.ps1' | Remove-Item
Get-ChildItem (Join-Path $pkg 'tools/wt') -Filter 'wt.config.json' -File | Remove-Item

$zip = Join-Path $OutDir "$name.zip"
if (Test-Path $zip) { Remove-Item $zip }
Compress-Archive -Path $pkg -DestinationPath $zip
Remove-Item $stage -Recurse -Force

$hash = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLowerInvariant()
Set-Content (Join-Path $OutDir 'SHA256SUMS.txt') "$hash  $name.zip" -Encoding utf8NoBOM
Set-Content (Join-Path $OutDir 'NOTAS.md') $notes -Encoding utf8NoBOM
Write-Host "Pacote: $zip"
Write-Host "SHA256: $hash"
