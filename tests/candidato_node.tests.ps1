#requires -Version 7.0
$ErrorActionPreference='Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/ferramentas/node/candidato_node.ps1')
$script:Checks=0
function Assert($ok,$why){if(!$ok){throw $why};$script:Checks++}
function MustFail([scriptblock]$action,[string]$why){$failed=$false;try{$null=& $action}catch{$failed=$true};Assert $failed $why}
$fixtureRoot=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot ('.runtime-node-candidate-'+[guid]::NewGuid().ToString('N')+'[literal] espaço')))
if(Test-Path -LiteralPath $fixtureRoot){throw 'Fixture root preexistente'}
[void][IO.Directory]::CreateDirectory($fixtureRoot)
$node=Join-Path $fixtureRoot 'node.exe'
$old=Join-Path $fixtureRoot '.node.candidate.preexisting.exe'
$script:SeenPaths=[Collections.Generic.List[string]]::new()
$script:BadActionRan=$false
try{
 [IO.File]::WriteAllText($node,'preexisting-node')
 [IO.File]::WriteAllText($old,'preexisting-candidate')
 $result=Invoke-NodeCandidateFile -Root $fixtureRoot -Action {
  param($path,$writer)
  Assert ([string]::Equals([IO.Path]::GetDirectoryName($path),$fixtureRoot,[StringComparison]::OrdinalIgnoreCase) -and [IO.Path]::GetFileName($path).StartsWith('.node.candidate.',[StringComparison]::Ordinal) -and $path.EndsWith('.exe',[StringComparison]::Ordinal)) 'Candidato dentro da raiz literal'
  $script:SeenPaths.Add($path)
  Assert ([IO.File]::Exists($path) -and $writer.CanRead -and $writer.CanWrite) 'Arquivo/stream ja existem no callback'
  $blocked=$false;$other=$null
  try{$other=[IO.File]::Open($path,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::ReadWrite)}catch [IO.IOException]{$blocked=$true}finally{if($null -ne $other){$other.Dispose()}}
  Assert $blocked 'Stream de escrita exclusivo'
  $writer.WriteByte(7);$writer.Flush()
  'callback-ok'
 }
 Assert ($result -ceq 'callback-ok' -and -not [IO.File]::Exists($script:SeenPaths[0])) 'Retorno propagado e cleanup apos sucesso'
 $result=Invoke-NodeCandidateFile -Root $fixtureRoot -Action {param($path,$writer)$script:SeenPaths.Add($path);$writer.WriteByte(8);$writer.Dispose();'closed-ok'}
 Assert ($result -ceq 'closed-ok' -and -not [IO.File]::Exists($script:SeenPaths[1])) 'Callback pode fechar writer antes da verificacao posterior'
 MustFail {Invoke-NodeCandidateFile -Root $fixtureRoot -Action {param($path,$writer)$script:SeenPaths.Add($path);$writer.WriteByte(9);throw 'controlled-callback'}} 'Propagar falha do callback'
 Assert (-not [IO.File]::Exists($script:SeenPaths[2])) 'Cleanup apos callback falho'
 Assert (($script:SeenPaths|Select-Object -Unique).Count -eq 3) 'Novos nomes em cada tentativa observada'
 foreach($bad in @(' ',(Join-Path $fixtureRoot 'missing'),$node)){
  MustFail {Invoke-NodeCandidateFile -Root $bad -Action {$script:BadActionRan=$true}} 'Root invalido recusado'
 }
 MustFail {Invoke-NodeCandidateFile -Root $fixtureRoot -Action $null} 'Action nula recusada'
 Assert (-not $script:BadActionRan) 'Nao executar callback com root invalido'
 Assert ([IO.File]::ReadAllText($node) -ceq 'preexisting-node' -and [IO.File]::ReadAllText($old) -ceq 'preexisting-candidate') 'Preservar conteudo dos preexistentes'
 Assert (@([IO.Directory]::EnumerateFiles($fixtureRoot)).Count -eq 2 -and -not [IO.Directory]::Exists((Join-Path $fixtureRoot 'missing'))) 'Sem candidatos restantes nem root criado por engano'
}finally{
 # Cleanup nao recursivo: apenas caminhos conhecidos e verificados dentro desta fixture.
 foreach($p in @($node,$old)+$script:SeenPaths.ToArray()){
  if(-not [string]::Equals([IO.Path]::GetDirectoryName([IO.Path]::GetFullPath($p)),$fixtureRoot,[StringComparison]::OrdinalIgnoreCase)){throw 'Cleanup fora da fixture proibido'}
  if([IO.File]::Exists($p)){[IO.File]::Delete($p)}
 }
 if(-not [string]::Equals([IO.Path]::GetDirectoryName($fixtureRoot),[IO.Path]::GetFullPath($PSScriptRoot),[StringComparison]::OrdinalIgnoreCase)){throw 'Cleanup root invalido'}
 if([IO.Directory]::Exists($fixtureRoot)){[IO.Directory]::Delete($fixtureRoot,$false)}
}
'NODE_CANDIDATE_PASS checks='+$script:Checks+'; owned isolated fixtures; no network/binary execution/installation'
