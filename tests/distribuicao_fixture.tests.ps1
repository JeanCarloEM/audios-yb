#requires -Version 7.0
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'suporte/distribuicao_fixture.ps1')
$work=Join-Path $PSScriptRoot ('.runtime-structure-distribution-'+[guid]::NewGuid().ToString('N'))
$case=Join-Path $work 'distribuicao com acento á'
Copy-ProductionFixture -RepositoryRoot $repo -Destination $case -IncludeMain
$sources=@(Get-ChildItem -LiteralPath (Join-Path $repo 'src') -Recurse -File -Filter '*.ps1')+@(Get-Item -LiteralPath (Join-Path $repo 'baixar_audios_ytdlp.ps1'))
foreach($source in $sources){
 $target=Join-Path $case ([IO.Path]::GetRelativePath($repo,$source.FullName))
 if((Get-FileHash -LiteralPath $source.FullName).Hash -cne (Get-FileHash -LiteralPath $target).Hash){throw 'Distribuicao divergente'}
}
$roots=@(Get-ChildItem -LiteralPath $case -File -Filter '*.ps1')
if($roots.Count -ne 1 -or $roots[0].Name -cne 'baixar_audios_ytdlp.ps1'){throw 'Fixture achatou a arvore'}
Copy-ProductionFixture -RepositoryRoot $repo -Destination $case -IncludeMain
. (Join-Path $case 'src/infraestrutura/ambiente_portatil.ps1')
$layout=Get-ScriptLayout -ScriptPath (Join-Path $case 'baixar_audios_ytdlp.ps1')
if($layout.Root -cne $case){throw 'Raiz de dados passou a depender de src'}
$foreign=Join-Path $work 'preexistente';[void][IO.Directory]::CreateDirectory($foreign)
$sentinel=Join-Path $foreign 'baixar_audios_ytdlp.ps1'
[IO.File]::WriteAllBytes($sentinel,[byte[]](17,23,41))
$hash=(Get-FileHash -LiteralPath $sentinel).Hash;$failed=$false
try{Copy-ProductionFixture -RepositoryRoot $repo -Destination $foreign -IncludeMain}catch{$failed=$true}
if(-not $failed -or (Get-FileHash -LiteralPath $sentinel).Hash -cne $hash){throw 'Arquivo alheio foi substituido'}
$failed=$false
try{Copy-ProductionFixture -RepositoryRoot $repo -Destination $repo}catch{$failed=$true}
if(-not $failed){throw 'Aceitou destino de producao'}
"STRUCTURE_DISTRIBUTION_PASS files=$($sources.Count) hierarchy=preserved idempotent=true foreign_preserved=true"
