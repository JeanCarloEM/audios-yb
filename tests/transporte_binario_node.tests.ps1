#requires -Version 7.0
$ErrorActionPreference='Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/ferramentas/node/transporte_binario_node.ps1')
# Transporte injetado somente nos testes; nenhum acesso de rede.
Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Net;
using System.Net.Http;
using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
public sealed class NodeBinaryProbeHandler : HttpMessageHandler {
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
public sealed class NodeBinaryProbeContent : HttpContent {
 private readonly byte[] data;
 public int Reads;
 public bool Disposed;
 public Stream Body;
 public NodeBinaryProbeContent(byte[] d) {data=d;}
 protected override bool TryComputeLength(out long length) {length=0;return false;}
 protected override Task SerializeToStreamAsync(Stream stream, TransportContext context) {return stream.WriteAsync(data,0,data.Length);}
 protected override Task<Stream> CreateContentReadStreamAsync() {Reads++;return Task.FromResult<Stream>(Body ?? new MemoryStream(data,false));}
 protected override void Dispose(bool disposing) {Disposed=true;base.Dispose(disposing);}
}
public sealed class NodeBinaryBlockingStream : Stream {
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
 $r.Content=[NodeBinaryProbeContent]::new([Text.Encoding]::ASCII.GetBytes($Body))
 if($Location){$r.Headers.Location=[uri]::new($Location,[UriKind]::RelativeOrAbsolute)}
 return $r
}
function MustFail([scriptblock]$Action,[string]$Why){$failed=$false;try{$null=& $Action}catch{$failed=$true};Assert $failed $Why}
$url='https://nodejs.org/dist/v22.23.0/win-x64/node.exe'
$hash='ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'
foreach($case in @(@{arch='x64';length=$null},@{arch='x86';length=[long]3},@{arch='arm64';length=$null})){
 $u='https://nodejs.org/dist/v22.23.0/win-'+$case.arch+'/node.exe'
 $h=[NodeBinaryProbeHandler]::new();$r=Reply 200;$content=$r.Content
 if($null -ne $case.length){$content.Headers.ContentLength=$case.length}
 $h.Replies.Enqueue($r);$d=[IO.MemoryStream]::new()
 try{
  $p=Receive-NodeBinaryStream -Uri $u -Destination $d -MaxBytes ([long]10) -ExpectedSha256 $hash -Handler $h -TimeoutSeconds 5
  Assert ($p -is [hashtable] -and (($p.Keys|Sort-Object)-join '|') -ceq 'sha256|size' -and $p.size -eq 3 -and $p.sha256 -ceq $hash) 'Recibo verificado'
  Assert ([Text.Encoding]::ASCII.GetString($d.ToArray()) -ceq 'abc' -and $d.CanWrite) 'Bytes/stream destino emprestado'
  Assert ($h.Seen.Count -eq 1 -and $h.Seen[0] -ceq $u -and $h.Agent -ceq 'node-binary-downloader/1.0' -and $h.TokenWasCancellable) 'Pedido fechado/agent/token'
  Assert ($content.Disposed -and -not $h.Disposed) 'Response propria liberada/handler emprestado'
 }finally{$d.Dispose();$h.Dispose()}
}
foreach($u in @('http://nodejs.org/dist/v22.23.0/win-x64/node.exe','https://nodejs.org.evil.test/dist/v22.23.0/win-x64/node.exe','https://evil.test/x','https://u:p@nodejs.org/dist/v22.23.0/win-x64/node.exe','https://nodejs.org:8443/dist/v22.23.0/win-x64/node.exe','https://nodejs.org/dist/v22.23.0/win-x64/node.exe?q=x','https://nodejs.org/dist/v22.23.0/win-x64/node.exe#x','https://nodejs.org/dist/v21.1.0/win-x64/node.exe','https://nodejs.org/dist/V22.23.0/win-x64/node.exe','https://nodejs.org/dist/v022.23.0/win-x64/node.exe','https://nodejs.org/dist/latest/win-x64/node.exe','https://nodejs.org/dist/v22.23.0/win-arm/node.exe','https://nodejs.org/dist/v22.23.0/win-x64/NODE.EXE','https://nodejs.org/dist/v22.23.0/node-v22.23.0-win-x64.zip')){
 $h=[NodeBinaryProbeHandler]::new();$d=[IO.MemoryStream]::new()
 try{
  MustFail {Receive-NodeBinaryStream -Uri $u -Destination $d -MaxBytes ([long]10) -ExpectedSha256 $hash -Handler $h} 'URI invalida deve falhar'
  Assert ($h.Seen.Count -eq 0 -and $d.Length -eq 0) 'Falhar antes de request/IO'
 }finally{$d.Dispose();$h.Dispose()}
}
foreach($code in @(301,302,303,307,308,206,404,500)){
 $h=[NodeBinaryProbeHandler]::new();$r=Reply $code '' $url;$content=$r.Content;$h.Replies.Enqueue($r);$d=[IO.MemoryStream]::new()
 try{
  MustFail {Receive-NodeBinaryStream -Uri $url -Destination $d -MaxBytes ([long]10) -ExpectedSha256 $hash -Handler $h} 'Recusar status/redirect'
  Assert ($h.Seen.Count -eq 1 -and $content.Disposed -and $d.Length -eq 0) 'Sem segundo pedido ou bytes'
 }finally{$d.Dispose();$h.Dispose()}
}
foreach($length in @([long]0,[long]9)){
 $h=[NodeBinaryProbeHandler]::new();$r=Reply 200;$content=$r.Content;$content.Headers.ContentLength=$length;$h.Replies.Enqueue($r);$d=[IO.MemoryStream]::new()
 try{
  MustFail {Receive-NodeBinaryStream -Uri $url -Destination $d -MaxBytes ([long]3) -ExpectedSha256 $hash -Handler $h} 'ContentLength invalido'
  Assert ($content.Reads -eq 0 -and $content.Disposed -and $d.Length -eq 0) 'Recusar tamanho antes do corpo'
 }finally{$d.Dispose();$h.Dispose()}
}
foreach($length in @([long]2,[long]4)){
 $h=[NodeBinaryProbeHandler]::new();$r=Reply 200;$content=$r.Content;$content.Headers.ContentLength=$length;$h.Replies.Enqueue($r);$d=[IO.MemoryStream]::new()
 try{
  MustFail {Receive-NodeBinaryStream -Uri $url -Destination $d -MaxBytes ([long]10) -ExpectedSha256 $hash -Handler $h} 'ContentLength deve concordar com bytes finais'
  Assert ($content.Disposed -and $d.Length -eq 3 -and $d.CanWrite) 'Falha nao publica/fecha/limpa destino emprestado'
 }finally{$d.Dispose();$h.Dispose()}
}
foreach($bad in @(@{body='abcd';sha=$hash;length=0},@{body='abc';sha=('a'*64);length=3})){
 $h=[NodeBinaryProbeHandler]::new();$r=Reply 200 $bad.body;$content=$r.Content;$h.Replies.Enqueue($r);$d=[IO.MemoryStream]::new()
 try{
  MustFail {Receive-NodeBinaryStream -Uri $url -Destination $d -MaxBytes ([long]3) -ExpectedSha256 $bad.sha -Handler $h} 'Overflow/hash divergente'
  Assert ($content.Disposed -and $d.Length -eq $bad.length -and $d.CanWrite) 'Propagar erro e manter posse do chamador'
 }finally{$d.Dispose();$h.Dispose()}
}
$ro=[IO.MemoryStream]::new([Text.Encoding]::ASCII.GetBytes('x'),$false)
try{
 foreach($bad in @(@{Destination=$null},@{Destination=$ro},@{MaxBytes=3},@{MaxBytes=[long]0},@{MaxBytes=[long]536870913},@{ExpectedSha256=$null},@{ExpectedSha256=('A'*64)})){
  $h=[NodeBinaryProbeHandler]::new();$d=[IO.MemoryStream]::new();$v=@{Uri=$url;Destination=$d;MaxBytes=[long]10;ExpectedSha256=$hash;Handler=$h}
  foreach($k in $bad.Keys){$v[$k]=$bad[$k]}
  try{MustFail {Receive-NodeBinaryStream @v} 'Guardas antes do envio';Assert ($h.Seen.Count -eq 0 -and $d.Length -eq 0) 'Entrada invalida nao envia'}finally{$d.Dispose();$h.Dispose()}
 }
}finally{$ro.Dispose()}
$h=[NodeBinaryProbeHandler]::new();$d=[IO.MemoryStream]::new();$cts=[Threading.CancellationTokenSource]::new()
try{$cts.Cancel();MustFail {Receive-NodeBinaryStream -Uri $url -Destination $d -MaxBytes ([long]10) -ExpectedSha256 $hash -Handler $h -CancellationToken $cts.Token} 'Precancellamento';Assert ($h.Seen.Count -eq 0 -and $d.Length -eq 0) 'Token externo impede envio'}finally{$cts.Dispose();$d.Dispose();$h.Dispose()}
$h=[NodeBinaryProbeHandler]::new();$h.WaitForCancellation=$true;$d=[IO.MemoryStream]::new();$watch=[Diagnostics.Stopwatch]::StartNew()
try{MustFail {Receive-NodeBinaryStream -Uri $url -Destination $d -MaxBytes ([long]10) -ExpectedSha256 $hash -Handler $h -TimeoutSeconds 1} 'Timeout headers';Assert ($h.TokenWasCancellable -and $watch.Elapsed.TotalSeconds -lt 10) 'Cancelar headers finitamente'}finally{$d.Dispose();$h.Dispose()}
$h=[NodeBinaryProbeHandler]::new();$r=Reply 200;$blocked=[NodeBinaryBlockingStream]::new();$r.Content.Body=$blocked;$content=$r.Content;$h.Replies.Enqueue($r);$d=[IO.MemoryStream]::new()
try{MustFail {Receive-NodeBinaryStream -Uri $url -Destination $d -MaxBytes ([long]10) -ExpectedSha256 $hash -Handler $h -TimeoutSeconds 1} 'Timeout corpo';Assert ($blocked.TokenWasCancellable -and $blocked.WasCancelled -and $content.Disposed -and $d.CanWrite) 'ReadAsync cancelado/posse preservada'}finally{$d.Dispose();$h.Dispose()}
'NODE_BINARY_TRANSPORT_PASS checks='+$script:Checks+'; HTTP fake/synthetic bytes; no real download/execution/installation'
