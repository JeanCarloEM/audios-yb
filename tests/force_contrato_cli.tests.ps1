#requires -Version 7.0
param([ValidateSet('interativo','sem_evidencia','vocal_incompativel','conflito')][string]$Scenario='interativo')
$ErrorActionPreference='Stop'
$repo=Split-Path $PSScriptRoot -Parent
$template=Join-Path $PSScriptRoot 'force_busca_cli.tests.ps1'
if((Get-FileHash -LiteralPath $template).Hash -cne '2BD55C1E2FB8AEDC59C8593C4E62E3A664041B013CD60E393DDEA5C6F3735BF8'){throw 'Template alterado'}
$tokens=$null;$errors=$null;$ast=[Management.Automation.Language.Parser]::ParseFile($template,[ref]$tokens,[ref]$errors)
$stop=@($ast.EndBlock.Statements|Where-Object {$_ -is [Management.Automation.Language.AssignmentStatementAst] -and $_.Left -is [Management.Automation.Language.VariableExpressionAst] -and $_.Left.VariablePath.UserPath -ceq 'log'})
if($errors.Count -or $stop.Count -ne 1){throw 'Setup ambiguo'}
$harnessScriptsRoot=$PSScriptRoot
$contractSetupPrefix=@($ast.EndBlock.Statements|Where-Object {$_.Extent.StartOffset -lt $stop[0].Extent.StartOffset})
foreach($statement in $contractSetupPrefix){
 if($statement -is [Management.Automation.Language.AssignmentStatementAst] -and $statement.Left -is [Management.Automation.Language.VariableExpressionAst] -and $statement.Left.VariablePath.UserPath -ceq 'Scenario'){continue}
 $snippet=$statement.Extent.Text.Replace('$PSScriptRoot','$harnessScriptsRoot')
 . ([scriptblock]::Create($snippet))
}
$config.no_input=($Scenario -ne 'interativo')
$config.fixed=$false;$config.unique=$false
[IO.File]::WriteAllText((Join-Path $case 'cenario.json'),($config|ConvertTo-Json -Depth 8))
if($Scenario -ceq 'sem_evidencia'){
 $manifest=Join-Path $case 'manifesto-real-fixture.json'
 if(-not [IO.File]::Exists($manifest)){throw 'Manifesto independente ausente'}
 [IO.File]::Move($manifest,($manifest+'.disabled'))
}
if($Scenario -ceq 'vocal_incompativel'){
 $runner=[IO.File]::ReadAllText($scriptPath)
 $marker='# vocal-preference-input-v1-end'
 if(([regex]::Matches($runner,[regex]::Escape($marker))).Count -ne 1){throw 'Checkpoint vocal ambiguo'}
 # Resultado sintetico somente no harness, ligado ao SHA da fonte real; nao simula detector no produto.
 $injection=$marker+[Environment]::NewLine+"            "+'$rec['+"'deteccao_vocal'"+']=@{status='+"'conclusivo'"+';presenca=$true;origem_sha256='+"'"+$hash+"'}"
 $runner=$runner.Replace($marker,$injection)
 [IO.File]::WriteAllText($scriptPath,$runner,[Text.UTF8Encoding]::new($false))
}
$argsCli=@('-NoProfile','-NonInteractive','-File',$scriptPath)
switch($Scenario){
 interativo{$argsCli+='-Interativo'}
 conflito{$argsCli+=@('-Force','-Interativo')}
 vocal_incompativel{$argsCli+=@('-Force','-PreferenciaVocal','instrumentais')}
 default{$argsCli+='-Force'}
}
$log=Join-Path $case ('contrato-'+$Scenario+'.log')
& 'C:\Program Files\PowerShell\7\pwsh.exe' @argsCli *> $log
$exit=$LASTEXITCODE
$statePath=Join-Path $case 'destino/.controle/estado.json'
if($Scenario -ceq 'conflito'){
 if($exit -ne 2 -or [IO.File]::Exists($statePath)){throw ('Conflito nao recusado antes de estado; '+$log)}
 'FORCE_CONTRACT_PASS conflito; '+$case
 exit 0
}
if($exit -ne 0){throw ('CLI falhou; '+$log)}
$state=Get-Content -LiteralPath $statePath -Raw|ConvertFrom-Json -AsHashtable
$r=@($state.registros.Values)[0]
$counts=Get-Content -LiteralPath $config.log -Raw|ConvertFrom-Json
$finals=@(Get-ChildItem -LiteralPath (Join-Path $case 'destino') -File -Filter '*.m4a')
if($Scenario -ceq 'interativo'){
 if($r.resultado -cne 'baixado' -or $counts.reads -ne 4 -or $counts.downloads -ne 1 -or $finals.Count -ne 1){throw ('Interacao legitima alterada; '+$r.resultado+'; '+$r.motivo+'; '+$log)}
 foreach($section in @($r,$state.videos.TestVideo01,$r.auditoria)){
  $p=$section.aprovacao_musical
  if($section.ContainsKey('selecao_tecnica') -or $p.versao -ne 1 -or -not $p.artista_musica_conferidos -or -not $p.versao_conferida -or -not $p.sem_vocais_conferido){throw 'Confirmacao humana legitima perdida'}
 }
 if((Get-FileHash -LiteralPath $finals[0].FullName).Hash.ToLowerInvariant() -cne $hash){throw 'Hash final divergente'}
}else{
 if($r.resultado -in @('baixado','existente') -or $counts.reads -ne 0 -or $counts.downloads -ne 1 -or $finals.Count -ne 0){throw ('Force dispensou validacao tecnica; '+$r.motivo+'; '+$log)}
 $kept=Join-Path $case 'destino/.controle/fontes/TestVideo01/256.m4a'
 if((Get-FileHash -LiteralPath $kept).Hash.ToLowerInvariant() -cne $hash){throw 'Fonte negativa nao preservada'}
 if($Scenario -ceq 'sem_evidencia' -and $r.resultado -cne 'pendente_qualidade'){throw 'Ausencia de evidencia sem diagnostico correto'}
 if($Scenario -ceq 'vocal_incompativel' -and $r.auditoria.vocal.status -cne 'incompativel'){throw 'Conclusao vocal ligada a fonte ignorada'}
}
if((Get-FileHash -LiteralPath $csv).Hash -cne $csvHash -or (Get-FileHash -LiteralPath $fixture).Hash.ToLowerInvariant() -cne $hash){throw 'CSV/fixture alterados'}
'FORCE_CONTRACT_PASS '+$Scenario+'; '+$case
