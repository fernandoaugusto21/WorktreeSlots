#Requires -Version 7
# Sandbox: modo ref do attach (-Ref/-Kind) — checkout detached de uma ref remota num slot, faixa pelo tipo
# da operação, estado ocupado pelo registro, detach, move e painel. Um repo com remoto bare e a branch
# da ref (homolog) presa no checkout principal. Não toca em nada fora de -Sandbox.
param([Parameter(Mandatory)][string]$Engine, [Parameter(Mandatory)][string]$Sandbox)
$ErrorActionPreference = 'Stop'
# Saída dos pwsh filhos lida como UTF-8, qualquer que seja o console de quem dispara (I26).
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$env:GIT_AUTHOR_NAME = 'sbx'; $env:GIT_AUTHOR_EMAIL = 'sbx@example.invalid'
$env:GIT_COMMITTER_NAME = 'sbx'; $env:GIT_COMMITTER_EMAIL = 'sbx@example.invalid'
Remove-Item Env:WT_CONFIG -ErrorAction SilentlyContinue
if (Test-Path $Sandbox) { throw "Sandbox já existe: $Sandbox" }
function G { param([string]$Dir) $out = & git -C $Dir @args 2>&1; if ($LASTEXITCODE) { throw "git $args em ${Dir}: $out" }; $out }

# ---- montagem
$outer = Join-Path $Sandbox 'outer'; $tools = Join-Path $outer 'tools\wt'; $pool = Join-Path $outer 'wt'
$alpha = Join-Path $Sandbox 'repos\alpha'; $shared = Join-Path $Sandbox 'shared-alpha'; $hookLog = Join-Path $Sandbox 'hooks.log'
New-Item -ItemType Directory -Force $tools, $alpha, $shared | Out-Null
Copy-Item "$Engine\*" $tools -Recurse
Remove-Item "$tools\profiles\*.ps1"; Remove-Item "$tools\wt.config.json" -ErrorAction SilentlyContinue
G $outer init -q -b main; Set-Content "$outer\.gitignore" "/wt/`n/tools/"; G $outer add .; G $outer commit -q -m outer
Set-Content "$shared\keep.txt" 'conteúdo do destino da junction'

Set-Content "$alpha\README.md" alpha; Set-Content "$alpha\.gitignore" "shared`n"
G $alpha init -q -b develop; G $alpha add .; G $alpha commit -q -m init
G $Sandbox init -q --bare "$Sandbox\remotes\alpha.git"
G $alpha remote add origin ("$Sandbox\remotes\alpha.git" -replace '\\', '/'); G $alpha push -q -u origin develop
# homolog: um commit a mais, publicada e presa no checkout principal (o caso que o modo ref resolve).
G $alpha switch -q -c homolog; Set-Content "$alpha\rc.txt" rc; G $alpha add rc.txt; G $alpha commit -q -m rc; G $alpha push -q -u origin homolog
$homologSha = "$(G $alpha rev-parse origin/homolog)".Trim()

Set-Content "$tools\profiles\alpha.ps1" -Encoding utf8NoBOM -Value @"
@{
    Root = '$alpha'
    Harvest = @{ Enabled = `$true }
    PostAttachHook = { param(`$Ctx)
        `$l = Join-Path `$Ctx.Path 'shared'; if (-not (Test-Path `$l)) { New-Item -ItemType Junction -Path `$l -Target '$shared' | Out-Null }
        Add-Content -Path '$hookLog' -Value "pos `$(`$Ctx.Slot) branch=`$(`$Ctx.Branch) ref=`$(`$Ctx.Ref) sha=`$(`$Ctx.RefSha) kind=`$(`$Ctx.Kind)" }
    PreDetachHook = { param(`$Ctx) Add-Content -Path '$hookLog' -Value "pre `$(`$Ctx.Slot) branch=`$(`$Ctx.Branch) ref=`$(`$Ctx.Ref) kind=`$(`$Ctx.Kind)" }
}
"@
@{ slotPolicyStrict = $true; userLabel = ''; slotPolicy = @(
    @{ label = 'hotfix'; pattern = '^hf-'; slots = @('g1', 'g2') },
    @{ label = 'feature'; pattern = '^fb-'; slots = @('g3', 'g4', 'g5') }) } |
    ConvertTo-Json -Depth 5 | Set-Content "$tools\wt.config.json" -Encoding utf8NoBOM

# ---- utilitários
$results = [Collections.Generic.List[object]]::new()
function Run([string]$Script, [string[]]$A) {
    $out = & pwsh -NoProfile -File (Join-Path $tools $Script) @A 2>&1 | ForEach-Object { "$_" }
    [pscustomobject]@{ Exit = $LASTEXITCODE; Out = ($out -join "`n") }
}
function Check([string]$Id, [string]$Desc, [bool]$Ok, [string]$Detail = '') {
    $results.Add([pscustomobject]@{ Id = $Id; Ok = $(if ($Ok) { 'OK' } else { 'FALHOU' }); Desc = $Desc; Detail = $Detail })
}
function Reg { if (Test-Path "$pool\.slots.json") { Get-Content "$pool\.slots.json" -Raw | ConvertFrom-Json -AsHashtable } else { @{} } }
function Panel { if (Test-Path "$pool\README.md") { Get-Content "$pool\README.md" -Raw } else { '' } }
function BranchOf([string]$Slot) { if (Test-Path "$pool\$Slot\.git") { (& git -C "$pool\$Slot" branch --show-current 2>$null) } else { '' } }
function HeadOf([string]$Slot) { if (Test-Path "$pool\$Slot\.git") { "$(& git -C "$pool\$Slot" rev-parse HEAD 2>$null)".Trim() } else { '' } }
function Row([string]$Slot) { (Panel) -split "`n" | Where-Object { $_ -like "| **$Slot**_*" -or $_ -like "| **$Slot** *" } | Select-Object -First 1 }
$refArgs = @('-Repo', 'alpha', '-Ref', 'origin/homolog', '-Kind', 'feature', '-Ticket', 'PR-12', '-Purpose', 'suíte da PR 12', '-NoFetch')
Push-Location $Sandbox
try {

# R1 attach por ref: faixa do -Kind, detached no sha, registro, gancho; a branch no principal fica intacta
$r = Run 'Attach-WtSlot.ps1' $refArgs
$g = Reg
Check 'R1a' 'ref -> 1º slot da faixa feature (g3), detached no sha da ref' ($r.Exit -eq 0 -and (HeadOf 'g3') -eq $homologSha -and -not (BranchOf 'g3')) $r.Out
Check 'R1b' 'registro: ref, refSha, kind, ticket e propósito; sem branch' ($g['g3'].ref -eq 'origin/homolog' -and $g['g3'].refSha -eq $homologSha -and $g['g3'].kind -eq 'feature' -and $g['g3'].ticket -eq 'PR-12' -and $g['g3'].purpose -eq 'suíte da PR 12' -and -not $g['g3'].ContainsKey('branch')) ($g | ConvertTo-Json -Depth 5)
Check 'R1c' 'gancho pós-attach recebe Ref/RefSha/Kind e Branch vazio' ((Get-Content $hookLog -Raw) -match "pos g3 branch= ref=origin/homolog sha=$homologSha kind=feature" -and (Test-Path "$pool\g3\shared\keep.txt")) (Get-Content $hookLog -Raw)
Check 'R1d' 'checkout principal continua em homolog (branch local não tocada)' ("$(G $alpha branch --show-current)".Trim() -eq 'homolog') ''

# R2 validação antes de qualquer efeito
$before = Get-Content "$pool\.slots.json" -Raw
$r = Run 'Attach-WtSlot.ps1' @('-Repo', 'alpha', '-Ref', 'origin/homolog', '-Kind', 'release', '-Ticket', 'PR-1', '-Purpose', 'x', '-NoFetch')
Check 'R2a' '-Kind inexistente recusado, lista as faixas' ($r.Exit -ne 0 -and $r.Out -match "'release' não é faixa" -and $r.Out -match 'hotfix, feature') $r.Out
$r = Run 'Attach-WtSlot.ps1' @('-Repo', 'alpha', '-Ref', 'origin/homolog', '-Ticket', 'PR-1', '-Purpose', 'x', '-NoFetch')
Check 'R2b' 'sem -Kind com política: recusado' ($r.Exit -ne 0 -and $r.Out -match '-Ref exige -Kind') $r.Out
$r = Run 'Attach-WtSlot.ps1' @('-Repo', 'alpha', '-Ref', 'origin/homolog', '-Kind', 'feature', '-Purpose', 'x', '-NoFetch')
Check 'R2c' 'sem -Ticket: recusado' ($r.Exit -ne 0 -and $r.Out -match '-Ref exige -Ticket') $r.Out
$r = Run 'Attach-WtSlot.ps1' @('-Repo', 'alpha', '-Ref', 'origin/homolog', '-Kind', 'feature', '-Ticket', 'PR-1', '-NoFetch')
Check 'R2d' 'sem -Purpose: recusado' ($r.Exit -ne 0 -and $r.Out -match '-Ref exige -Purpose') $r.Out
$r = Run 'Attach-WtSlot.ps1' @('-Repo', 'alpha', '-Ref', 'origin/nao-existe', '-Kind', 'feature', '-Ticket', 'PR-1', '-Purpose', 'x', '-NoFetch')
Check 'R2e' 'ref que não resolve: recusada' ($r.Exit -ne 0 -and $r.Out -match "não resolve para um commit") $r.Out
$r = Run 'Attach-WtSlot.ps1' @('-Repo', 'alpha', '-Branch', 'fb-x', '-Ref', 'origin/homolog', '-Kind', 'feature', '-Ticket', 'PR-1', '-Purpose', 'x', '-NoFetch')
Check 'R2f' '-Branch e -Ref juntos: erro de parâmetros' ($r.Exit -ne 0) $r.Out
Check 'R2g' 'nenhuma recusa mexeu no registro nem criou slot' ((Get-Content "$pool\.slots.json" -Raw) -eq $before -and -not (Test-Path "$pool\g4")) ''

# R3 ref por sha e pela faixa hotfix
$r = Run 'Attach-WtSlot.ps1' @('-Repo', 'alpha', '-Ref', $homologSha, '-Kind', 'hotfix', '-Ticket', 'RC-3', '-Purpose', 'rc de hotfix', '-NoFetch')
Check 'R3' 'ref por sha, -Kind hotfix -> g1' ($r.Exit -eq 0 -and (HeadOf 'g1') -eq $homologSha -and (Reg)['g1'].kind -eq 'hotfix') $r.Out

# R4 slot de ref é ocupado: painel e escolha de slot
$r = Run 'Update-WtStatus.ps1' @('-NoFetch')
$row = Row 'g3'
Check 'R4a' 'painel: g3 ocupado (ref, feature), ref com sha curto, ticket e propósito' ($row -match '🔵 ocupado \(ref, feature\)' -and $row -match "ref ``origin/homolog @$($homologSha.Substring(0, 7))``" -and $row -match 'PR-12' -and $row -match 'suíte da PR 12') $row
Check 'R4b' 'console do Update mostra a ref' ($r.Exit -eq 0 -and $r.Out -match 'ref origin/homolog @') $r.Out
$r = Run 'Attach-WtSlot.ps1' @('-Repo', 'alpha', '-Branch', 'fb-a', '-NoFetch')
Check 'R4c' 'attach seguinte da faixa pula o slot de ref (fb-a -> g4)' ($r.Exit -eq 0 -and (BranchOf 'g4') -eq 'fb-a' -and (HeadOf 'g3') -eq $homologSha) $r.Out
$r = Run 'Attach-WtSlot.ps1' @('-Repo', 'alpha', '-Branch', 'fb-b', '-Slot', 'g3', '-NoFetch')
Check 'R4d' '-Slot apontando para slot de ref: recusado, nomeia a ref' ($r.Exit -ne 0 -and $r.Out -match "ref 'origin/homolog @" -and (HeadOf 'g3') -eq $homologSha) $r.Out
$r = Run 'Convert-WtSlot.ps1' @('-Slot', 'g3', '-Empty', '-NoFetch')
Check 'R4e' 'Convert recusa slot de ref' ($r.Exit -ne 0 -and (Test-Path "$pool\g3\.git")) $r.Out

# R5 HEAD movido à mão: aviso no painel, estado continua ocupado
G "$pool\g3" switch -q --detach origin/develop
$r = Run 'Update-WtStatus.ps1' @('-NoFetch')
$row = Row 'g3'
Check 'R5' 'HEAD fora da ref registrada: aviso, segue ocupado' ($row -match 'HEAD saiu da ref registrada' -and $row -match '🔵 ocupado') $row
G "$pool\g3" switch -q --detach $homologSha

# R6 Move de slot de ref: dentro da faixa leva o registro; fora é recusado
$r = Run 'Move-WtSlot.ps1' @('-From', 'g1', '-To', 'g6')
Check 'R6a' 'Move de ref para fora da faixa do tipo: recusado' ($r.Exit -ne 0 -and $r.Out -match "fora da faixa 'hotfix'" -and (HeadOf 'g1') -eq $homologSha) $r.Out
$r = Run 'Move-WtSlot.ps1' @('-From', 'g1', '-To', 'g2')
$g = Reg
Check 'R6b' 'Move dentro da faixa: registro de ref vai junto, gancho recebe a ref' ($r.Exit -eq 0 -and (HeadOf 'g2') -eq $homologSha -and $g['g2'].ref -eq $homologSha -and $g['g2'].kind -eq 'hotfix' -and -not $g.ContainsKey('g1') -and (Get-Content $hookLog -Raw) -match "pos g2 branch= ref=$homologSha") $r.Out

# R7 Detach de slot de ref: por -Branch aponta o -Slot; sujo sem -Stash recusa; com -Stash faz harvest e libera
$r = Run 'Detach-WtSlot.ps1' @('-Branch', 'origin/homolog', '-NoFetch')
Check 'R7a' 'Detach -Branch <ref>: recusado, sugere -Slot' ($r.Exit -ne 0 -and $r.Out -match 'é a ref do slot g3' -and $r.Out -match '-Slot g3') $r.Out
Set-Content "$pool\g3\resultado-suite.md" 'suíte verde'
$r = Run 'Detach-WtSlot.ps1' @('-Slot', 'g3', '-NoFetch')
Check 'R7b' 'slot de ref sujo sem -Stash: recusado e continua ocupado' ($r.Exit -ne 0 -and $r.Out -match 'tem alterações locais' -and (Reg)['g3'].ref -eq 'origin/homolog') $r.Out
Remove-Item "$alpha\resultado-suite.md" -ErrorAction SilentlyContinue
$r = Run 'Detach-WtSlot.ps1' @('-Slot', 'g3', '-Stash', '-DeleteBranch', '-NoFetch')
$g = Reg
$stash = (G $alpha stash list) -join "`n"
Check 'R7c' 'detach com -Stash: harvest copiou o arquivo novo para o principal' ($r.Exit -eq 0 -and (Get-Content "$alpha\resultado-suite.md") -eq 'suíte verde') $r.Out
Check 'R7d' 'stash rotulado com a ref; -DeleteBranch só avisa' ($stash -match 'wt-detach g3 ref origin/homolog @' -and $r.Out -match 'sem branch: -DeleteBranch ignorado') "$stash`n$($r.Out)"
Check 'R7e' 'registro: sem ref/refSha/kind, com repo e freedAt; HEAD na base' (-not $g['g3'].ContainsKey('ref') -and -not $g['g3'].ContainsKey('kind') -and $g['g3'].repo -eq 'alpha' -and $g['g3'].freedAt -and (HeadOf 'g3') -eq "$(G $alpha rev-parse origin/develop)".Trim()) ($g | ConvertTo-Json -Depth 5)
Check 'R7f' 'gancho pré-detach recebeu a ref' ((Get-Content $hookLog -Raw) -match 'pre g3 branch= ref=origin/homolog kind=feature') (Get-Content $hookLog -Raw)
$r = Run 'Update-WtStatus.ps1' @('-NoFetch')
Check 'R7g' 'painel: g3 volta a livre' ((Row 'g3') -match '🟢 livre') (Row 'g3')

# R8 slot livre de novo aceita branch; o registro não herda campos de ref
$r = Run 'Attach-WtSlot.ps1' @('-Repo', 'alpha', '-Branch', 'fb-c', '-Slot', 'g3', '-NoFetch')
$g = Reg
Check 'R8' 'branch no slot que foi de ref: sem ref/refSha/kind no registro' ($r.Exit -eq 0 -and (BranchOf 'g3') -eq 'fb-c' -and -not $g['g3'].ContainsKey('ref') -and -not $g['g3'].ContainsKey('refSha') -and -not $g['g3'].ContainsKey('kind')) ($g | ConvertTo-Json -Depth 5)

# R9 sem política: -Kind opcional, qualquer slot
Remove-Item "$tools\wt.config.json"
Set-Content "$tools\wt.config.json" -Encoding utf8NoBOM -Value '{ "userLabel": "" }'
$r = Run 'Attach-WtSlot.ps1' @('-Repo', 'alpha', '-Ref', 'origin/develop', '-Ticket', 'PR-9', '-Purpose', 'sem política', '-NoFetch')
$g = Reg
$slot = @($g.Keys | Where-Object { $g[$_].ticket -eq 'PR-9' })
Check 'R9' 'sem política: -Ref sem -Kind aceito, sem kind no registro' ($r.Exit -eq 0 -and $slot.Count -eq 1 -and $g[$slot[0]].ref -eq 'origin/develop' -and -not $g[$slot[0]].ContainsKey('kind')) $r.Out

} catch {
    # Estado inesperado no meio da bateria: registra como falha e mostra o que já rodou.
    Check 'ABORT' "bateria interrompida depois de $($results.Count) verificação(ões)" $false "$($_.Exception.Message)`n$($_.ScriptStackTrace)"
} finally { Pop-Location }
$results | Format-Table Id, Ok, Desc -AutoSize | Out-String -Width 200
$results | Where-Object Ok -ne 'OK' | ForEach-Object { "---- $($_.Id)`n$($_.Detail)" }
# Linha final parseável (I9) e exit 1 com falha ou sem verificação (I8).
$failed = @($results | Where-Object Ok -ne 'OK').Count
"RESUMO Test-Ref: $($results.Count - $failed) OK, $failed FALHOU"
if ($failed -or $results.Count -eq 0) { exit 1 }
