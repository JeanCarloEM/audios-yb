#requires -Version 7.0
$ErrorActionPreference='Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/ferramentas/node/verificacao_candidato_node.ps1')
$script:Checks=0
function Assert($ok,$why){if(!$ok){throw $why};$script:Checks++}
function MustFail([scriptblock]$action,[string]$why){$failed=$false;try{$null=& $action}catch{$failed=$true};Assert $failed $why}
$root=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot ('.runtime-node-verify-'+[guid]::NewGuid().ToString('N')+'[literal]')))
if(Test-Path -LiteralPath $root){throw 'Fixture preexistente'}
[void][IO.Directory]::CreateDirectory($root)
$path=Join-Path $root 'candidate.exe'
$hash='ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'
$script:Calls=0;$script:Actions=0;$script:Held=$null
$goodReply=@{code=[int]0;timeout=$false;out=('v22.23.0'+[char]13+[char]10);err=''}
$script:Reply=$goodReply
$invoker={
 param($exe,$argv,$seconds)
 $script:Calls++
 Assert ($exe -ceq $path -and $argv -is [string[]] -and $argv.Count -eq 1 -and $argv[0] -ceq '--version' -and $seconds -eq 15) 'Invoker recebe somente --version e timeout fixo15'
 $blocked=$false;$writer=$null
 try{$writer=[IO.File]::Open($exe,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::ReadWrite)}catch [IO.IOException]{$blocked=$true}finally{if($null -ne $writer){$writer.Dispose()}}
 Assert $blocked 'Hash/readlock permanece durante invocacao'
 return $script:Reply
}
$consumer={
 param($metadata,$lockedPath,$reader)
 $script:Actions++;$script:Held=$reader
 Assert ($metadata -is [hashtable] -and (($metadata.Keys|Sort-Object)-join '|') -ceq 'contract_version|tool|version' -and $metadata.contract_version -is [int] -and $metadata.contract_version -eq 1 -and $metadata.tool -ceq 'node' -and $metadata.version -ceq 'v22.23.0') 'Metadata de versao exata'
 Assert ($lockedPath -ceq $path -and $reader.CanRead -and -not $reader.CanWrite -and $reader.Position -eq 0 -and $reader.ReadByte() -eq 97) 'Action recebe mesma fonte validada/rebobinada/read-only'
 'accepted'
}
try{
 [IO.File]::WriteAllBytes($path,[Text.Encoding]::ASCII.GetBytes('abc'))
 $base=@{Path=$path;ExpectedSize=[long]3;ExpectedSha256=$hash;ExpectedVersion='v22.23.0';Invoker=$invoker;Action=$consumer}
 $r=Invoke-WithVerifiedNodeCandidate @base
 Assert ($r -ceq 'accepted' -and $script:Calls -eq 1 -and $script:Actions -eq 1 -and -not $script:Held.CanRead) 'Retorno/fechamento do lock apos sucesso'
 $writer=[IO.File]::Open($path,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None);$writer.Dispose()
 foreach($bad in @(@{ExpectedSha256=('a'*64)},@{ExpectedSize=[long]4},@{ExpectedSize=3},@{ExpectedVersion='V22.23.0'},@{ExpectedVersion='v21.9.0'},@{ExpectedVersion='v22.23.0-rc.1'},@{Path='relative.exe'},@{Invoker=$null},@{Action=$null})){
  $v=$base.Clone();foreach($k in $bad.Keys){$v[$k]=$bad[$k]};$script:Calls=0;$script:Actions=0
  MustFail {Invoke-WithVerifiedNodeCandidate @v} 'Entrada/hash/tamanho invalidos'
  Assert ($script:Calls -eq 0 -and $script:Actions -eq 0) 'Nao invocar nem aceitar antes das verificacoes'
 }
 foreach($bad in @($null,@{code=1;timeout=$false;out='v22.23.0';err=''},@{code='0';timeout=$false;out='v22.23.0';err=''},@{code=0;timeout=$true;out='v22.23.0';err=''},@{code=0;timeout=$false;out='v22.23.1';err=''},@{code=0;timeout=$false;out='v22.23.0';err='warning'},@{code=0;timeout=$false;out=('x'*257);err=''},@{code=0;timeout=$false;out='v22.23.0';err=$null})){
  $script:Reply=$bad;$script:Calls=0;$script:Actions=0
  MustFail {Invoke-WithVerifiedNodeCandidate @base} 'Resposta/versao invalida'
  Assert ($script:Calls -eq 1 -and $script:Actions -eq 0) 'Action so apos resposta valida'
 }
 $script:Reply=$goodReply;$script:Held=$null
 $v=$base.Clone();$v.Action={param($metadata,$p,$stream)$script:Held=$stream;throw 'controlled-consumer'}
 MustFail {Invoke-WithVerifiedNodeCandidate @v} 'Propagar falha do consumidor'
 Assert ($null -ne $script:Held -and -not $script:Held.CanRead) 'Fechar lock tambem no erro do consumidor'
 Assert ([IO.File]::ReadAllText($path) -ceq 'abc') 'Fonte preservada'
}finally{
 if(-not [string]::Equals([IO.Path]::GetDirectoryName($path),$root,[StringComparison]::OrdinalIgnoreCase) -or -not [string]::Equals([IO.Path]::GetDirectoryName($root),[IO.Path]::GetFullPath($PSScriptRoot),[StringComparison]::OrdinalIgnoreCase)){throw 'Cleanup fora da fixture proibido'}
 if([IO.File]::Exists($path)){[IO.File]::Delete($path)}
 if([IO.Directory]::Exists($root)){[IO.Directory]::Delete($root,$false)}
}
'NODE_VERIFIED_CANDIDATE_PASS checks='+$script:Checks+'; stub invoker/synthetic file; no real Node execution/download/installation'
