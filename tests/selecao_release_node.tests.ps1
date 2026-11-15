#requires -Version 7.0
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$path=Join-Path $root 'src/ferramentas/node/selecao_release_node.ps1'
$t=$null;$e=$null;$a=[Management.Automation.Language.Parser]::ParseFile($path,[ref]$t,[ref]$e)
if($e.Count -or $a.EndBlock.Statements.Count -ne 1 -or $a.EndBlock.Statements[0] -isnot [Management.Automation.Language.FunctionDefinitionAst]){throw 'Modulo deve conter somente uma funcao'}
. $path
$n=0
function Assert($ok,$why){if(!$ok){throw $why};$script:n++}
$m=[IO.File]::ReadAllText((Join-Path $root 'tests/fixtures/node-index.selected.json'))
foreach($arch in @('X64','Arm64')){Assert ((Select-NodeLtsRelease -Metadata $m -Architecture $arch) -ceq 'v26.13.1') 'Projecao oficial deve escolher LTS estavel26.13.1'}
# Os casos seguintes sao sinteticos; politica de maior versao e independente da implementacao.
$synthetic='[{"version":"v24.8.0","lts":"Test","files":["win-x64-exe","win-x86-exe"]},{"version":"v26.1.0","lts":"Test","files":["win-x64-exe"]},{"version":"v28.0.0","lts":false,"files":["win-x64-exe"]},{"version":"v30.0.0-rc.1","lts":false,"files":["win-x64-exe"]}]'
Assert ((Select-NodeLtsRelease -Metadata $synthetic -Architecture 'X64') -ceq 'v26.1.0') 'Maior LTS, sem presumir ordem ou aceitar current/prerelease'
Assert ((Select-NodeLtsRelease -Metadata $synthetic -Architecture 'X86') -ceq 'v24.8.0') 'Fallback para LTS com arquivo da arquitetura'
$rows=@($synthetic|ConvertFrom-Json);[array]::Reverse($rows);$reversed=ConvertTo-Json -InputObject $rows -Depth 8 -Compress
Assert ((Select-NodeLtsRelease -Metadata $reversed -Architecture 'X64') -ceq 'v26.1.0') 'Invariante de ordenacao'
$script:negative=0
function MustFail([hashtable]$override){$script:negative++;$v=@{Metadata=$m;Architecture='X64'};foreach($k in $override.Keys){$v[$k]=$override[$k]};$failed=$false;try{$null=Select-NodeLtsRelease @v}catch{$failed=$true};Assert $failed ("Negativo"+$script:negative+" deveria falhar")}
foreach($bad in @($null,42,@('X64'),'x64','ARM64','Other')){MustFail @{Architecture=$bad}}
foreach($bad in @($null,42,@('x'),'',('x'*2097153),'{}','[]','[true]','[{"version":"v26.0.0","lts":true,"files":["win-x64-exe"]}]','[{"version":"v26.0.0","lts":"Test","files":[42]}]','[{"version":"v26.0.0","version":"v24.0.0","lts":"Test","files":["win-x64-exe"]}]','[{"Version":"v26.0.0","lts":"Test","files":["win-x64-exe"]}]','[{"version":"v26.0.0","Lts":"Test","files":["win-x64-exe"]}]','[{"version":"v26.0.0","lts":"Test","Files":["win-x64-exe"]}]','[{"version":"v26.0.0","lts":"Test"}]','[{"version":"v26.0.0","lts":"","files":["win-x64-exe"]}]','[{"version":"v21.99.0","lts":"Old","files":["win-x64-exe"]}]','[{"version":"V26.0.0","lts":"Test","files":["win-x64-exe"]}]','[{"version":"v026.0.0","lts":"Test","files":["win-x64-exe"]}]','[{"version":"v26.0.0","lts":"Test","files":["WIN-X64-EXE"]}]')){MustFail @{Metadata=$bad}}

# Regressao: o indice real possui campos extras; validar criticos mesmo em nao-candidatos.
$extra=$m.Replace('"lts":','"date":"2026-11-13","extra":{},"lts":')
Assert ((Select-NodeLtsRelease -Metadata $extra -Architecture 'X64') -ceq 'v26.13.1') 'Campos desconhecidos nao contam como criticos'
$good='{"version":"v26.13.1","lts":"Lithium","files":["win-x64-exe"]}'
foreach($bad in @('{"version":"v28.0.0","lts":false}','{"version":"v26.13.1","lts":false,"files":[]}','{"version":"v28.0.0","Version":"v28.0.0","lts":false,"files":[]}','{"version":"v28.0.0","lts":false,"files":[42]}','{"version":"v28.0.0","lts":true,"files":[]}')){
 MustFail @{Metadata=('['+$good+','+$bad+']')}
}
$unsupported='[{"version":"v21.0.0","lts":"Old","files":["win-x64-exe"]},'+$good+']'
Assert ((Select-NodeLtsRelease -Metadata $unsupported -Architecture 'X64') -ceq 'v26.13.1') 'Versao antiga e ignorada entre candidatas validas'
$wrongFile='[{"version":"v30.0.0","lts":"Test","files":["WIN-X64-EXE"]},'+$good+']'
Assert ((Select-NodeLtsRelease -Metadata $wrongFile -Architecture 'X64') -ceq 'v26.13.1') 'Nome de arquivo deve ser Ordinal'
'NODE_LTS_SELECTION_PASS checks='+$n+'; canonical_projection+synthetic; no_network_or_binary_execution'
