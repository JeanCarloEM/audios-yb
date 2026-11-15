#requires -Version 7.0
param([string]$SeedCase)
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
$pwsh=(Get-Process -Id $PID).Path
. (Join-Path $PSScriptRoot 'suporte/distribuicao_fixture.ps1')
if([string]::IsNullOrWhiteSpace($SeedCase)){
 $output=@(& $pwsh -NoProfile -File (Join-Path $PSScriptRoot 'force_busca_cli.tests.ps1'))
 if($LASTEXITCODE -ne 0){throw 'Preparacao independente falhou'}
 $markers=@($output|Where-Object {$_ -like 'SEARCH_PRODUCER_PASS valid; *'})
 if($markers.Count -ne 1){throw 'Recibo de preparacao ambiguo'}
 $SeedCase=$markers[0].Substring('SEARCH_PRODUCER_PASS valid; '.Length)
}
$seed=[IO.Path]::GetFullPath($SeedCase)
if(-not $seed.StartsWith(([IO.Path]::GetFullPath($PSScriptRoot)+[IO.Path]::DirectorySeparatorChar),[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetRelativePath($PSScriptRoot,$seed) -notmatch '^\.runtime-'){throw 'Seed fora dos artefatos de teste'}
$proof=Get-Content -LiteralPath (Join-Path $seed 'prova-busca-produtora.json') -Raw|ConvertFrom-Json
$mainHash=(Get-FileHash -LiteralPath (Join-Path $repo 'baixar_audios_ytdlp.ps1')).Hash
if($proof.main_sha256 -cne $mainHash){throw 'Seed nao corresponde ao principal atual'}
$work=Join-Path $PSScriptRoot ('.runtime-structure-unicode-'+[guid]::NewGuid().ToString('N'))
$case=Join-Path $work 'copia com acento á e 日本語'
$foreign=Join-Path $work 'cwd externo'
[void][IO.Directory]::CreateDirectory($case);[void][IO.Directory]::CreateDirectory($foreign)
Copy-ProductionFixture -RepositoryRoot $repo -Destination $case
foreach($name in @('baixar_audios_ytdlp.ps1','faixas.csv','cenario.json','origem.txt','manifesto-real-fixture.json')){
 [IO.File]::Copy((Join-Path $seed $name),(Join-Path $case $name),$false)
}
$config=Get-Content -LiteralPath (Join-Path $case 'cenario.json') -Raw|ConvertFrom-Json -AsHashtable
$config.offline=$false;$config.downloads=0;$config.remotes=0;$config.reads=0
$config.log=Join-Path $case 'contadores.json'
[IO.File]::WriteAllText((Join-Path $case 'cenario.json'),($config|ConvertTo-Json -Depth 8))
[IO.File]::WriteAllText((Join-Path $foreign 'faixas.csv'),'CSV isca invalido')
$csvHash=(Get-FileHash -LiteralPath (Join-Path $case 'faixas.csv')).Hash
$main=Join-Path $case 'baixar_audios_ytdlp.ps1'
Push-Location $foreign
try{& $pwsh -NoProfile -File $main -Force *> (Join-Path $case 'primeiro.log');$code=$LASTEXITCODE}finally{Pop-Location}
if($code -ne 0){throw ('CLI Unicode falhou: '+(Join-Path $case 'primeiro.log'))}
$state=Get-Content -LiteralPath (Join-Path $case 'destino/.controle/estado.json') -Raw|ConvertFrom-Json -AsHashtable
$records=@($state.registros.Values);$counts=Get-Content -LiteralPath $config.log -Raw|ConvertFrom-Json
$finals=@(Get-ChildItem -LiteralPath (Join-Path $case 'destino') -File -Filter '*.m4a')
if($records.Count -ne 1 -or $records[0].resultado -cne 'baixado' -or $records[0].codec -cne 'aac' -or $records[0].selecao_tecnica.versao -ne 4 -or $finals.Count -ne 1 -or $counts.downloads -ne 1 -or $counts.reads -ne 0){throw 'Contrato AAC/Force/CWD divergente'}
if($records[0].ContainsKey('aprovacao_musical') -or (Get-FileHash -LiteralPath $finals[0].FullName).Hash.ToLowerInvariant() -cne $config.hash){throw 'Prova humana falsa ou fonte alterada'}
if(Test-Path -LiteralPath (Join-Path $foreign 'destino')){throw 'Destino foi criado no cwd'}
$finalHash=(Get-FileHash -LiteralPath $finals[0].FullName).Hash
$config.offline=$true;$config.downloads=0;$config.remotes=0;$config.reads=0
[IO.File]::WriteAllText((Join-Path $case 'cenario.json'),($config|ConvertTo-Json -Depth 8))
Push-Location $repo
try{& $pwsh -NoProfile -File $main -NaoInterativo *> (Join-Path $case 'offline.log');$code=$LASTEXITCODE}finally{Pop-Location}
if($code -ne 0){throw 'Reuso offline falhou'}
$state=Get-Content -LiteralPath (Join-Path $case 'destino/.controle/estado.json') -Raw|ConvertFrom-Json -AsHashtable
$counts=Get-Content -LiteralPath $config.log -Raw|ConvertFrom-Json
if(@($state.registros.Values)[0].resultado -cne 'existente' -or $counts.downloads -ne 0 -or $counts.remotes -ne 0 -or $counts.reads -ne 0 -or (Get-FileHash -LiteralPath $finals[0].FullName).Hash -cne $finalHash){throw 'Reuso mudou arquivo ou pediu transporte/interacao'}
if((Get-FileHash -LiteralPath (Join-Path $case 'faixas.csv')).Hash -cne $csvHash -or (Get-FileHash -LiteralPath (Join-Path $repo 'baixar_audios_ytdlp.ps1')).Hash -cne $mainHash){throw 'CSV ou producao modificados'}
"STRUCTURE_UNICODE_CLI_PASS cwd=2 force_downloads=1 offline_downloads=0 prompts=0 source_reused=true case=$case"
