#requires -Version 7.0
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/ferramentas/node/instalacao_node.ps1')
# Transporte injetado somente nos testes; nenhum acesso de rede.
Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Net;
using System.Net.Http;
using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
public sealed class NodeInstallProbeHandler : HttpMessageHandler {
 public readonly Queue<HttpResponseMessage> Replies = new Queue<HttpResponseMessage>();
 public readonly List<string> Seen = new List<string>();
 public bool WaitForCancellation;
 public bool TokenWasCancellable;
 public string Agent;
 public bool Disposed;
 protected override void Dispose(bool disposing) {Disposed=true;base.Dispose(disposing);}
 protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage r, CancellationToken token) {
  Seen.Add(r.RequestUri.AbsoluteUri); Agent=r.Headers.UserAgent.ToString(); TokenWasCancellable=token.CanBeCanceled;
  if(WaitForCancellation) return Wait(token);
  if(Replies.Count==0) throw new InvalidOperationException("Unexpected request");
  return Task.FromResult(Replies.Dequeue());
 }
 private async Task<HttpResponseMessage> Wait(CancellationToken t) {await Task.Delay(Timeout.Infinite,t);return null;}
}
public sealed class NodeInstallProbeContent : HttpContent {
 private readonly byte[] data;
 public int Reads;
 public bool Disposed;
 public Stream Body;
 public NodeInstallProbeContent(byte[] d) {data=d;}
 protected override bool TryComputeLength(out long length) {length=0;return false;}
 protected override Task SerializeToStreamAsync(Stream stream, TransportContext context) {return stream.WriteAsync(data,0,data.Length);}
 protected override Task<Stream> CreateContentReadStreamAsync() {Reads++;return Task.FromResult<Stream>(Body ?? new MemoryStream(data,false));}
 protected override void Dispose(bool disposing) {Disposed=true;base.Dispose(disposing);}
}
public sealed class NodeInstallBlockingStream : Stream {
 public bool TokenWasCancellable;
 public bool WasCancelled;
 public override bool CanRead {get{return true;}}
 public override bool CanSeek {get{return false;}}
 public override bool CanWrite {get{return false;}}
 public override long Length {get{throw new NotSupportedException();}}
 public override long Position {get{throw new NotSupportedException();}set{throw new NotSupportedException();}}
 public override void Flush() {throw new NotSupportedException();}
 public override long Seek(long x, SeekOrigin o) {throw new NotSupportedException();}
 public override void SetLength(long x) {throw new NotSupportedException();}
 public override void Write(byte[] b,int x,int n) {throw new NotSupportedException();}
 public override int Read(byte[] b,int x,int n) {throw new InvalidOperationException("Synchronous body Read forbidden");}
 public override async Task<int> ReadAsync(byte[] b,int x,int n,CancellationToken token) {
  TokenWasCancellable=token.CanBeCanceled;
  try {await Task.Delay(Timeout.Infinite,token);}catch(OperationCanceledException){WasCancelled=true;throw;}
  return 0;
 }
}
'@
$script:Checks=0
function Assert($Ok,[string]$Why){if(-not $Ok){throw $Why};$script:Checks++}
function Reply([int]$Code,[string]$Body='abc',[string]$Location=''){
 $r=[Net.Http.HttpResponseMessage]::new([Net.HttpStatusCode]$Code)
 $r.Content=[NodeInstallProbeContent]::new([Text.Encoding]::ASCII.GetBytes($Body))
 if($Location){$r.Headers.Location=[uri]::new($Location,[UriKind]::RelativeOrAbsolute)}
 return $r
}
function MustFail([scriptblock]$Action,[string]$Why){$failed=$false;try{$null=& $Action}catch{$failed=$true};Assert $failed $Why}
$script:Root=$repo
$work=Join-Path $PSScriptRoot ('.runtime-node-install-'+[guid]::NewGuid().ToString('N'))
if(Test-Path -LiteralPath $work){throw 'Fixture preexistente'}
[void][IO.Directory]::CreateDirectory($work)
$hash='ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'
$script:Calls=@();$script:WrongVersion=$false;$script:FakeTimeout=$false
function New-Case([string]$name){$p=Join-Path $work $name;[void][IO.Directory]::CreateDirectory($p);return $p}
function New-Handler([string]$Digest=$hash,[string]$Body='abc',[string]$Metadata=''){
 $h=[NodeInstallProbeHandler]::new()
 if(!$Metadata){$Metadata='[{"version":"v22.23.0","lts":"Synthetic","files":["win-x64-exe"]}]'}
 foreach($text in @($Metadata,($Digest+'  win-x64/node.exe'),$Body)){$h.Replies.Enqueue((Reply 200 $text))}
 return $h
}
$invoker={
 param($exe,$argv,$seconds)
 $blocked=$false;$writer=$null
 try{$writer=[IO.File]::Open($exe,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)}catch [IO.IOException]{$blocked=$true}finally{if($null -ne $writer){$writer.Dispose()}}
 $script:Calls+=,@{path=$exe;args=($argv -join '|');timeout=$seconds;hash=(Get-FileHash -LiteralPath $exe).Hash.ToLowerInvariant();blocked=$blocked}
 $v='v22.23.0';if($script:WrongVersion){$v='v22.23.1'}
 return @{code=[int]0;out=$v;err='';timeout=[bool]$script:FakeTimeout}
}
function Empty-Case([string]$root){Assert (@(Get-ChildItem -LiteralPath $root -Force).Count -eq 0) 'Falha deixou candidato/temporario/destino'}
$root=New-Case 'normal';$foreign=Join-Path $root '.node.candidate.foreign.exe';[IO.File]::WriteAllText($foreign,'foreign')
$h=New-Handler
try{
 $r=Install-NodeDependency -Root $root -Architecture X64 -Handler $h -Invoker $invoker
 Assert ($r -is [hashtable] -and (($r.Keys|Sort-Object)-join '|') -ceq 'contract_version|manifest_sha256|metadata_sha256|metadata_url|publication|version' -and $r.contract_version -is [int] -and $r.contract_version -eq 1) 'Recibo6/v1'
 Assert ($r.version -ceq 'v22.23.0' -and $r.publication.status -ceq 'published' -and $r.publication.sha256 -ceq $hash -and $r.publication.release_plan.url -ceq 'https://nodejs.org/dist/v22.23.0/win-x64/node.exe') 'Vinculo versao/hash/publicacao'
 Assert ($script:Calls.Count -eq 1 -and $script:Calls[0].blocked -and $script:Calls[0].hash -ceq $hash -and $script:Calls[0].args -ceq '--version' -and $script:Calls[0].timeout -eq 15) 'Invoker somente depois da verificacao/lock'
 Assert ($h.Seen.Count -eq 3 -and ($h.Seen -join '|') -ceq 'https://nodejs.org/dist/index.json|https://nodejs.org/dist/v22.23.0/SHASUMS256.txt|https://nodejs.org/dist/v22.23.0/win-x64/node.exe' -and -not $h.Disposed) 'Fluxo3pedidos/handleremprestado'
 Assert ([IO.File]::ReadAllText((Join-Path $root 'node.exe')) -ceq 'abc' -and [IO.File]::ReadAllText($foreign) -ceq 'foreign' -and @(Get-ChildItem -LiteralPath $root -Force -File).Count -eq 2) 'Bytes publicados/foreign preservado/candidato limpo'
}finally{$h.Dispose()}
$h=New-Handler;$script:Calls=@()
try{MustFail {Install-NodeDependency -Root $root -Architecture X64 -Handler $h -Invoker $invoker} 'Destino preexistente preservado';Assert ($h.Seen.Count -eq 0 -and $script:Calls.Count -eq 0 -and [IO.File]::ReadAllText((Join-Path $root 'node.exe')) -ceq 'abc') 'Sem pedidos/reexecucao/sobrescrita'}finally{$h.Dispose()}
foreach($case in @(@{name='bad_hash';digest=('0'*64);body='abc';version=$false;timeout=$false;calls=0},@{name='overflow_hash';digest=$hash;body='abcd';version=$false;timeout=$false;calls=0},@{name='wrong_version';digest=$hash;body='abc';version=$true;timeout=$false;calls=1},@{name='timeout';digest=$hash;body='abc';version=$false;timeout=$true;calls=1})){
 $root=New-Case $case.name;$h=New-Handler -Digest $case.digest -Body $case.body;$script:Calls=@();$script:WrongVersion=$case.version;$script:FakeTimeout=$case.timeout
 try{MustFail {Install-NodeDependency -Root $root -Architecture X64 -Handler $h -Invoker $invoker} 'Erro nao pode publicar';Assert ($script:Calls.Count -eq $case.calls) 'Ordem hash/execucao';Empty-Case $root}finally{$h.Dispose();$script:WrongVersion=$false;$script:FakeTimeout=$false}
}
$root=New-Case 'bad_metadata';$h=New-Handler -Metadata '{}';$script:Calls=@()
try{MustFail {Install-NodeDependency -Root $root -Architecture X64 -Handler $h -Invoker $invoker} 'Metadata invalida';Assert ($h.Seen.Count -eq 1 -and $script:Calls.Count -eq 0) 'Parar antes de manifesto/binario/exec';Empty-Case $root}finally{$h.Dispose()}
$root=New-Case 'bad_args'
foreach($bad in @(@{Architecture='x64'},@{Invoker=$null},@{Root=(Join-Path $work 'missing')})){
 $h=New-Handler;$script:Calls=@();$argsMap=@{Root=$root;Architecture='X64';Handler=$h;Invoker=$invoker};foreach($k in $bad.Keys){$argsMap[$k]=$bad[$k]}
 try{MustFail {Install-NodeDependency @argsMap} 'Precondicao invalida';Assert ($h.Seen.Count -eq 0 -and $script:Calls.Count -eq 0) 'Precondicao antes de rede';Empty-Case $root}finally{$h.Dispose()}
}
# Descritor pre-obtido: busca somente binario e usa snapshot independente.
$providedRoot=New-Case 'provided_descriptor';$h=New-Handler;$script:Calls=@()
try{
 $pre=Get-NodeReleaseDescriptor -Architecture X64 -Handler $h
 Assert ($h.Seen.Count -eq 2) 'Descritor adquirido antes da instalacao'
 $validDescriptor=$pre.Clone();$validDescriptor.release_plan=$pre.release_plan.Clone()
 $mutatingInvoker={
  param($exe,$argv,$seconds)
  $pre.manifest='invalid';$pre.release_plan.release_tag='v22.23.1';$pre.metadata_url='https://example.com'
  & $invoker $exe $argv $seconds
 }.GetNewClosure()
 $providedResult=Install-NodeDependency -Root $providedRoot -Architecture X64 -Handler $h -Invoker $mutatingInvoker -Descriptor $pre
 Assert ($h.Seen.Count -eq 3 -and $h.Seen[2] -ceq 'https://nodejs.org/dist/v22.23.0/win-x64/node.exe') 'Descritor fornecido evita nova aquisicao'
 Assert ($providedResult.version -ceq 'v22.23.0' -and $providedResult.metadata_url -ceq 'https://nodejs.org/dist/index.json' -and $providedResult.metadata_sha256 -ceq $validDescriptor.metadata_sha256 -and $providedResult.publication.release_plan.release_tag -ceq 'v22.23.0' -and [IO.File]::ReadAllText((Join-Path $providedRoot 'node.exe')) -ceq 'abc') 'Snapshot preserva plano/recibo/publicacao'
 Assert ($script:Calls.Count -eq 1 -and $script:Calls[0].blocked -and $script:Calls[0].hash -ceq $hash) 'Invoker depois do hash/lock com descritor fornecido'
 Assert ($pre.manifest -ceq 'invalid' -and $pre.release_plan.release_tag -ceq 'v22.23.1') 'Mutacao externa realmente exercida'
}finally{$h.Dispose()}
$caseIndex=0
foreach($invalidDescriptor in @($null,@{},$validDescriptor)){
 $root=New-Case ('provided_bad_'+$caseIndex);$h=New-Handler;$script:Calls=@()
 $badArch=if($caseIndex -eq 2){'X86'}else{'X64'}
 try{
  MustFail {Install-NodeDependency -Root $root -Architecture $badArch -Handler $h -Invoker $invoker -Descriptor $invalidDescriptor} 'Descritor fornecido invalido deve falhar'
  Assert ($h.Seen.Count -eq 0 -and $script:Calls.Count -eq 0) 'Descritor invalido antes de rede/invoker'
  Empty-Case $root
 }finally{$h.Dispose()}
 $caseIndex++
}
$h=New-Handler;$script:Calls=@()
try{
 MustFail {Install-NodeDependency -Root $providedRoot -Architecture X64 -Handler $h -Invoker $invoker -Descriptor $validDescriptor} 'Destino preexistente tambem preservado com descritor'
 Assert ($h.Seen.Count -eq 0 -and $script:Calls.Count -eq 0 -and [IO.File]::ReadAllText((Join-Path $providedRoot 'node.exe')) -ceq 'abc') 'Sem sobrescrita/rede com descritor preexistente'
}finally{$h.Dispose()}
# Colisao da factory antes de qualquer pedido; apenas entropia da funcao atual e substituida.
$t=$null;$e=$null;$a=[Management.Automation.Language.Parser]::ParseFile((Join-Path $repo 'src/ferramentas/node/candidato_node.ps1'),[ref]$t,[ref]$e)
$f=@($a.FindAll({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -ceq 'Invoke-NodeCandidateFile'},$false))
$entropy="[guid]::NewGuid().ToString('N')"
if($e.Count -or $f.Count -ne 1 -or ([regex]::Matches($f[0].Extent.Text,[regex]::Escape($entropy))).Count -ne 1){throw 'Factory ambigua'}
. ([scriptblock]::Create($f[0].Extent.Text.Replace($entropy,"'00000000000000000000000000000001'")))
$root=New-Case 'collision';$collision=Join-Path $root '.node.candidate.00000000000000000000000000000001.exe';[IO.File]::WriteAllText($collision,'other-owner')
$h=New-Handler;$script:Calls=@()
try{MustFail {Install-NodeDependency -Root $root -Architecture X64 -Handler $h -Invoker $invoker} 'CreateNew recusa colisao';Assert ($h.Seen.Count -eq 0 -and $script:Calls.Count -eq 0 -and [IO.File]::ReadAllText($collision) -ceq 'other-owner') 'Colisao nao transfere propriedade'}finally{$h.Dispose()}
'NODE_INSTALL_PIPELINE_PASS checks='+$script:Checks+'; HTTP/invoker simulated, IO real with synthetic bytes; no real Node execution/download; '+$work
