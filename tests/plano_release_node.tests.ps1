#requires -Version 7.0
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$t=$null;$e=$null;$a=[Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'src/ferramentas/node/plano_release_node.ps1'),[ref]$t,[ref]$e)
if($e.Count -or $a.EndBlock.Statements.Count -ne 1 -or $a.EndBlock.Statements[0] -isnot [Management.Automation.Language.FunctionDefinitionAst]){throw 'Modulo deve conter somente uma funcao'}
. (Join-Path $root 'src/ferramentas/node/plano_release_node.ps1')
$manifest=[IO.File]::ReadAllText((Join-Path $root 'tests/fixtures/node-v22.23.0-SHASUMS256.selected.txt'))
$n=0
function Assert($ok,$why){if(!$ok){throw $why};$script:n++}
$expect=@(
@{arch='X64';asset='win-x64/node.exe';sha='17347995af08dadcc73a1a154f0942559fbc3f37b9ba57d4576b4d2bcb2834a2'},
@{arch='X86';asset='win-x86/node.exe';sha='8b4369dd36679fcaf7146d6627d1ca1c1ea04bf933f91f9c61630d158df82bc0'},
@{arch='Arm64';asset='win-arm64/node.exe';sha='abe829ba4e4fbabdcf3117ac013ecbb61469c2ccebebb87f84b41c7cdd8dfaf9'})
foreach($x in $expect){
$p=New-NodeReleasePlan -Tag 'v22.23.0' -Manifest $manifest -Architecture $x.arch
Assert ($p -is [hashtable] -and ($p.Keys|Sort-Object) -join '|' -ceq 'architecture|asset_name|manifest_url|platform|release_tag|sha256|target_name|tool|url') 'Envelope9'
Assert ($p.architecture -ceq $x.arch -and $p.asset_name -ceq $x.asset -and $p.sha256 -ceq $x.sha) 'Vinculo arch/hash canonicamente esperado'
Assert ($p.url -ceq ('https://nodejs.org/dist/v22.23.0/'+$x.asset) -and $p.manifest_url -ceq 'https://nodejs.org/dist/v22.23.0/SHASUMS256.txt') 'URLs da mesma tag'
Assert ($p.tool -ceq 'node' -and $p.platform -ceq 'Windows' -and $p.release_tag -ceq 'v22.23.0' -and $p.target_name -ceq 'node.exe') 'Campos constantes'
}
function MustFail([hashtable]$override){$v=@{Tag='v22.23.0';Manifest=$manifest;Architecture='X64'};foreach($k in $override.Keys){$v[$k]=$override[$k]};$failed=$false;try{$null=New-NodeReleasePlan @v}catch [ArgumentException]{$failed=$true};Assert $failed 'Negativo deveria rejeitar com ArgumentException'}
foreach($bad in @($null,42,@('v22.23.0'),'V22.23.0','v21.99.0','v022.23.0','latest','v22.23.0/evil','v22.23.0-alpha')){MustFail @{Tag=$bad}}
foreach($bad in @($null,42,@('X64'),'x64','ARM64','Other')){MustFail @{Architecture=$bad}}
foreach($bad in @($null,42,@('x'),'','x',('x'*1048577),($manifest+([string][char]10)+'17347995af08dadcc73a1a154f0942559fbc3f37b9ba57d4576b4d2bcb2834a2  win-x64/node.exe'),('a'*64+'  WIN-X64/node.exe'),('a'*64+'  ../node.exe'),('a'*64+'  /node.exe'),('a'*64+'  win-x64\node.exe'))){MustFail @{Manifest=$bad}}
$upper='A'*64+' *win-x64/node.exe'+([string][char]13)+([string][char]10)
$p=New-NodeReleasePlan -Tag 'v24.1.0' -Manifest $upper -Architecture 'X64'
Assert ($p.sha256 -ceq ('a'*64) -and $p.url -ceq 'https://nodejs.org/dist/v24.1.0/win-x64/node.exe' -and $p.manifest_url -ceq 'https://nodejs.org/dist/v24.1.0/SHASUMS256.txt') 'GNU-star/CRLF/lowerhash/tag literal'
"NODE_RELEASE_PLAN_PROBE_PASS checks=$n; canonical_subset+synthetic; no_network_or_binary_execution"
