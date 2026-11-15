#requires -Version 7.0
$ErrorActionPreference='Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/ferramentas/node/copia_stream_node.ps1')
$script:Checks=0
function Assert($ok,$why){if(!$ok){throw $why};$script:Checks++}
function MustFail([scriptblock]$action,[string]$why){$failed=$false;try{$null=& $action}catch{$failed=$true};Assert $failed $why}
# SHA-256 de bytes ASCII abc/entrada vazia: vetores literais independentes da implementacao.
$abc=[Text.Encoding]::ASCII.GetBytes('abc')
$hash='ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'
foreach($max in @([long]3,[long]10)){
 $src=[IO.MemoryStream]::new($abc,$false);$dst=[IO.MemoryStream]::new()
 try{
  $r=Copy-CheckedNodeBinaryStream -Source $src -Destination $dst -MaxBytes $max -ExpectedSha256 $hash
  Assert ($r -is [hashtable] -and (($r.Keys|Sort-Object)-join '|') -ceq 'sha256|size') 'Recibo exato'
  Assert ($r.size -is [long] -and $r.size -eq 3 -and $r.sha256 -ceq $hash) 'Tamanho efetivo/hash'
  Assert ([Text.Encoding]::ASCII.GetString($dst.ToArray()) -ceq 'abc') 'Conteudo preservado inclusive menor que MaxBytes'
  Assert ($src.CanRead -and $dst.CanWrite) 'Streams emprestados permanecem abertos'
 }finally{$src.Dispose();$dst.Dispose()}
}
$src=[IO.MemoryStream]::new($abc,$false);$dst=[IO.MemoryStream]::new()
try{
 MustFail {Copy-CheckedNodeBinaryStream -Source $src -Destination $dst -MaxBytes ([long]2) -ExpectedSha256 $hash} 'Overflow deve falhar'
 Assert ($dst.Length -eq 0 -and $src.CanRead -and $dst.CanWrite) 'Chunk excessivo nao e escrito; streams abertos'
}finally{$src.Dispose();$dst.Dispose()}
$src=[IO.MemoryStream]::new($abc,$false);$dst=[IO.MemoryStream]::new()
try{
 MustFail {Copy-CheckedNodeBinaryStream -Source $src -Destination $dst -MaxBytes ([long]3) -ExpectedSha256 ('a'*64)} 'Hash divergente nao retorna recibo'
 Assert ($dst.Length -eq 3 -and $src.CanRead -and $dst.CanWrite) 'Falha nao fecha nem limpa recursos do chamador'
}finally{$src.Dispose();$dst.Dispose()}
$src=[IO.MemoryStream]::new();$dst=[IO.MemoryStream]::new()
try{MustFail {Copy-CheckedNodeBinaryStream -Source $src -Destination $dst -MaxBytes ([long]3) -ExpectedSha256 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855'} 'Binario vazio rejeitado mesmo com hash correto'}finally{$src.Dispose();$dst.Dispose()}
$src=[IO.MemoryStream]::new($abc,$false);$dst=[IO.MemoryStream]::new()
try{
 foreach($bad in @($null,3,@([long]3),'3',[long]0,[long]536870913)){
  MustFail {Copy-CheckedNodeBinaryStream -Source $src -Destination $dst -MaxBytes $bad -ExpectedSha256 $hash} 'MaxBytes long limitado obrigatorio'
 }
 foreach($bad in @($null,42,@('x'),('A'*64),('a'*63),('g'*64))){
  MustFail {Copy-CheckedNodeBinaryStream -Source $src -Destination $dst -MaxBytes ([long]3) -ExpectedSha256 $bad} 'Hash lowercase literal obrigatorio'
 }
 Assert ($src.Position -eq 0 -and $dst.Length -eq 0) 'Entradas invalidas falham antes de IO'
 $cts=[Threading.CancellationTokenSource]::new()
 try{
  $cts.Cancel()
  MustFail {Copy-CheckedNodeBinaryStream -Source $src -Destination $dst -MaxBytes ([long]3) -ExpectedSha256 $hash -CancellationToken $cts.Token} 'Cancelamento externo impede IO'
  Assert ($src.Position -eq 0 -and $dst.Length -eq 0) 'Precancelamento preserva streams'
 }finally{$cts.Dispose()}
}finally{$src.Dispose();$dst.Dispose()}
$shared=[IO.MemoryStream]::new($abc,$true)
try{MustFail {Copy-CheckedNodeBinaryStream -Source $shared -Destination $shared -MaxBytes ([long]3) -ExpectedSha256 $hash} 'Source e Destination distintos'}finally{$shared.Dispose()}
'NODE_BINARY_COPY_PASS checks='+$script:Checks+'; memory streams/synthetic bytes; no HTTP/binary execution/installation'
