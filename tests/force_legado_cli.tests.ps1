#requires -Version 7.0
param()
$Scenario='valid'
$ErrorActionPreference='Stop'
$fixtureScriptsRoot=$PSScriptRoot
$repo=Split-Path -Parent $PSScriptRoot
$baseline=Join-Path $PSScriptRoot 'cache_selecao_busca_cli.tests.ps1'
if((Get-FileHash -LiteralPath $baseline).Hash -cne '975E7EB1E070FFCBFB1ADE304DA7A4956F850916176C38D6135ECFC492BF8EE8'){throw 'Setup baseline alterado'}
$t=$null;$e=$null;$a=[Management.Automation.Language.Parser]::ParseFile($baseline,[ref]$t,[ref]$e)
$stop=@($a.EndBlock.Statements|Where-Object {$_ -is [Management.Automation.Language.AssignmentStatementAst] -and $_.Left -is [Management.Automation.Language.VariableExpressionAst] -and $_.Left.VariablePath.UserPath -ceq 'cliLog'})
if($e.Count -or $stop.Count -ne 1){throw 'Checkpoint setup ambiguo'}
# Reutiliza preparacao real existente, com URL de busca e sem chamar baseline direto.
$setup=@($a.EndBlock.Statements|Where-Object {$_.Extent.EndOffset -le $stop[0].Extent.StartOffset})
foreach($st in $setup){
 if($st -is [Management.Automation.Language.AssignmentStatementAst] -and $st.Left -is [Management.Automation.Language.VariableExpressionAst] -and $st.Left.VariablePath.UserPath -ceq 'fixtureScriptsRoot'){continue}
 elseif($st -is [Management.Automation.Language.AssignmentStatementAst] -and $st.Left -is [Management.Automation.Language.VariableExpressionAst] -and $st.Left.VariablePath.UserPath -ceq 'mode'){$mode='auto_sem_aprovacao'}
 elseif($st -is [Management.Automation.Language.AssignmentStatementAst] -and $st.Left -is [Management.Automation.Language.VariableExpressionAst] -and $st.Left.VariablePath.UserPath -ceq 'variant'){$variant=if($Scenario -ceq 'missing_evidence'){'missing_evidence'}else{'technical'}}
 else{. ([scriptblock]::Create($st.Extent.Text))}
}
switch($Scenario){
 'metadata_mismatch'{$config.variant='technical'}
 'id_mismatch'{$config.variant='bad_id'}
 'ambiguous'{$config.unique=$false}
}
[IO.File]::WriteAllText((Join-Path $case 'cenario.json'),($config|ConvertTo-Json -Depth 8))
# force-search-integration-v1
$config.unique=$false
$forcedDir=Join-Path $case 'src/selecao'
[void][IO.Directory]::CreateDirectory($forcedDir)
foreach($moduleName in @('selecao_forcada.ps1','prova_forcada.ps1')){
 if([IO.File]::Exists((Join-Path $forcedDir $moduleName))){if((Get-FileHash -LiteralPath (Join-Path $forcedDir $moduleName)).Hash -cne (Get-FileHash -LiteralPath (Join-Path $repo ('src/selecao/'+$moduleName))).Hash){throw "Auxiliar Force divergiu"}}else{[IO.File]::Copy((Join-Path $repo ('src/selecao/'+$moduleName)),(Join-Path $forcedDir $moduleName),$false)}
}
[IO.File]::WriteAllText((Join-Path $case 'cenario.json'),($config|ConvertTo-Json -Depth 8))
$log=Join-Path $case 'search-cli.log'
& 'C:\Program Files\PowerShell\7\pwsh.exe' -NoProfile -File $scriptPath -Force *> $log
if($LASTEXITCODE -ne 0){throw ('CLI busca falhou; '+$log)}
$statePath=Join-Path $case 'destino/.controle/estado.json'
# force-legacy-selection-v1: deriva estado sem prova musical/tecnica; nao fabrica aprovacao.
$legacyState=Get-Content -LiteralPath $statePath -Raw|ConvertFrom-Json -AsHashtable
foreach($section in (@($legacyState.registros.Values)+@($legacyState.videos.Values))){
 $null=$section.Remove('selecao_tecnica');$null=$section.Remove('aprovacao_musical')
 if($section.auditoria -is [Collections.IDictionary]){$null=$section.auditoria.Remove('selecao_tecnica');$null=$section.auditoria.Remove('aprovacao_musical')}
}
[IO.File]::WriteAllText($statePath,($legacyState|ConvertTo-Json -Depth 25))
$badCsv=Join-Path $case 'nao-confirmado.csv'
[pscustomobject]@{Ordem='1';VideoId='INVALID';ArtistaMusicaConferidos='NAO';VersaoConferida='NAO';SemVocaisConferido='NAO'}|Export-Csv -LiteralPath $badCsv -NoTypeInformation -Encoding utf8
$runner=[IO.File]::ReadAllText($scriptPath)
$tok=$null;$err=$null;$runnerAst=[Management.Automation.Language.Parser]::ParseInput($runner,[ref]$tok,[ref]$err)
$mocksToDeny=@($runnerAst.FindAll({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -ceq 'Invoke-Checked'},$true)|Sort-Object {$_.Extent.StartOffset})
if($err.Count -or $mocksToDeny.Count -ne 2){throw 'Mock de transporte ambiguo'}
$mockToDeny=$mocksToDeny[-1]
$deny="function Invoke-Checked([string[]]"+'$Arguments'+",[int]"+'$Timeout'+"=100){throw 'LEGACY_REDUNDANT_DOWNLOAD_FORBIDDEN'}"
$runner=$runner.Remove($mockToDeny.Extent.StartOffset,$mockToDeny.Extent.EndOffset-$mockToDeny.Extent.StartOffset).Insert($mockToDeny.Extent.StartOffset,$deny)
[IO.File]::WriteAllText($scriptPath,$runner,[Text.UTF8Encoding]::new($false))
$config.downloads=0;$config.reads=0;$config.remotes=0
[IO.File]::WriteAllText((Join-Path $case 'cenario.json'),($config|ConvertTo-Json -Depth 8))
& 'C:\Program Files\PowerShell\7\pwsh.exe' -NoProfile -NonInteractive -File $scriptPath -Force -AprovacoesCsv $badCsv *> (Join-Path $case 'legacy-force.log')
if($LASTEXITCODE -ne 0){throw 'CLI Force legado falhou'}
$state=Get-Content -LiteralPath $statePath -Raw|ConvertFrom-Json -AsHashtable
$records=@($state.registros.Values)
if($records.Count -ne 1){throw 'Registros divergentes'}
$r=$records[0];$counts=Get-Content -LiteralPath $config.log -Raw|ConvertFrom-Json
$expected='existente'
$downloads=0
if($r.resultado -cne $expected -or $counts.downloads -ne $downloads -or $counts.reads -ne 0){throw ('Busca '+$Scenario+' esperado='+$expected+' efetivo='+$r.resultado+'; '+$r.motivo+'; log='+$log)}
$dest=Join-Path $case 'destino'
$finals=@(Get-ChildItem -LiteralPath $dest -File -Filter '*.m4a')
if($Scenario -ceq 'valid'){
 if($finals.Count -ne 1 -or $r.criterio_selecao -cne 'busca_forcada_primeiro_coerente' -or $r.codec -cne 'aac'){throw 'Saida da busca incorreta'}
 foreach($section in @($r,$state.videos.TestVideo01,$r.auditoria,$state.videos.TestVideo01.auditoria)){
  $p=$section.selecao_tecnica
  if($section.ContainsKey('aprovacao_musical') -or $p.versao -ne 4 -or $p.video_id -cne 'TestVideo01' -or $p.criterio -cne 'busca_forcada_primeiro_coerente' -or $p.referencia.url_original -cne 'https://www.youtube.com/results?search_query=Artista+Faixa' -or $p.metadados.title -cne 'Artista - Faixa' -or $p.candidatos.Count -ne 2 -or $p.ContainsKey('sem_vocais_conferido')){throw 'Prova v4/flags persistidas invalidas'}
 }
 if($state.publicacoes_pendentes.Count -ne 0 -or (Get-FileHash -LiteralPath $finals[0].FullName).Hash.ToLowerInvariant() -cne $hash){throw 'Journal/hash divergentes'}
 # Mesmo CSV, agora offline: exercita cache v4 real apos producao real.
 $config.offline=$true;$config.remotes=0;$config.downloads=0;$config.reads=0
 [IO.File]::WriteAllText((Join-Path $case 'cenario.json'),($config|ConvertTo-Json -Depth 8))
 & 'C:\Program Files\PowerShell\7\pwsh.exe' -NoProfile -File $scriptPath -NaoInterativo *> (Join-Path $case 'search-reuse.log')
 if($LASTEXITCODE -ne 0){throw 'Reexecucao busca falhou'}
 $again=Get-Content -LiteralPath $statePath -Raw|ConvertFrom-Json -AsHashtable
 $counts=Get-Content -LiteralPath $config.log -Raw|ConvertFrom-Json
 if(@($again.registros.Values)[0].resultado -cne 'existente' -or $counts.remotes -ne 0 -or $counts.downloads -ne 0 -or $counts.reads -ne 0 -or (Get-FileHash -LiteralPath $finals[0].FullName).Hash.ToLowerInvariant() -cne $hash){throw 'Reuso offline da busca falhou'}
}else{
 if($finals.Count -ne 0){throw 'Negativo publicou audio'}
 if($Scenario -ceq 'missing_evidence'){
  $kept=Join-Path $dest '.controle/fontes/TestVideo01/256.m4a'
  if($r.selecao_tecnica.versao -ne 3 -or (Get-FileHash -LiteralPath $kept).Hash.ToLowerInvariant() -cne $hash){throw 'Fonte/prova nao preservadas'}
 }
}
if((Get-FileHash -LiteralPath $csv).Hash -cne $csvHash -or (Get-FileHash -LiteralPath $fixture).Hash.ToLowerInvariant() -cne $hash){throw 'CSV/fonte alterados'}
@{scenario=$Scenario;expected=$expected;result=$r.resultado;source_sha256=$hash;main_sha256=(Get-FileHash -LiteralPath (Join-Path $repo 'baixar_audios_ytdlp.ps1')).Hash;case=$case;scope='produtor Force com dois candidatos novoID, AAC real, IOremota simulada; nao verdade musical/vocal nem novoRowvideoexistente'}|ConvertTo-Json|Set-Content -LiteralPath (Join-Path $case 'prova-busca-produtora.json') -Encoding utf8
'LEGACY_FORCE_SELECTION_PASS; '+$case
