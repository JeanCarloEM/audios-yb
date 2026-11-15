#requires -Version 7.0
$ErrorActionPreference='Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/ferramentas/node/transporte_documentos_node.ps1')
# Transporte injetado somente nos testes; nenhum acesso de rede.
Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Net;
using System.Net.Http;
using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
public sealed class NodeDocumentProbeHandler : HttpMessageHandler {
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
public sealed class NodeDocumentProbeContent : HttpContent {
 private readonly byte[] data;
 public int Reads;
 public bool Disposed;
 public Stream Body;
 public NodeDocumentProbeContent(byte[] d) {data=d;}
 protected override bool TryComputeLength(out long length) {length=0;return false;}
 protected override Task SerializeToStreamAsync(Stream stream, TransportContext context) {return stream.WriteAsync(data,0,data.Length);}
 protected override Task<Stream> CreateContentReadStreamAsync() {Reads++;return Task.FromResult<Stream>(Body ?? new MemoryStream(data,false));}
 protected override void Dispose(bool disposing) {Disposed=true;base.Dispose(disposing);}
}
public sealed class NodeDocumentBlockingStream : Stream {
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
 $r.Content=[NodeDocumentProbeContent]::new([Text.Encoding]::ASCII.GetBytes($Body))
 if($Location){$r.Headers.Location=[uri]::new($Location,[UriKind]::RelativeOrAbsolute)}
 return $r
}
function MustFail([scriptblock]$Action,[string]$Why){$failed=$false;try{$null=& $Action}catch{$failed=$true};Assert $failed $Why}
$api='https://nodejs.org/dist/index.json'
$asset='https://nodejs.org/dist/v22.23.0/SHASUMS256.txt'
foreach($url in @($api,$asset)){
 $h=[NodeDocumentProbeHandler]::new();$r=Reply 200;$content=$r.Content;$h.Replies.Enqueue($r)
 $bytes=Get-NodeReleaseDocumentBytes -Uri $url -MaxBytes 3 -TimeoutSeconds 5 -Handler $h
 Assert ($bytes -is [byte[]] -and [Text.Encoding]::ASCII.GetString($bytes) -ceq 'abc') 'Bytes exatos'
 Assert ($h.Seen.Count -eq 1 -and $h.Seen[0] -ceq $url -and $h.Agent -ceq 'node-release-downloader/1.0' -and $h.TokenWasCancellable) 'URI/agent/token'
 Assert ($content.Disposed -and -not $h.Disposed) 'Response liberada e handler emprestado preservado'
 $h.Dispose()
}
foreach($url in @('http://nodejs.org/dist/index.json','https://nodejs.org.evil.test/dist/index.json','https://evil.test/x','https://u:p@nodejs.org/dist/index.json','https://nodejs.org:8443/dist/index.json','https://nodejs.org/dist/index.json?q=x','https://nodejs.org/dist/index.json#x','https://nodejs.org/dist/v21.1.0/SHASUMS256.txt','https://nodejs.org/dist/V22.23.0/SHASUMS256.txt','https://nodejs.org/dist/v022.23.0/SHASUMS256.txt','https://nodejs.org/dist/latest/SHASUMS256.txt','https://nodejs.org/dist/v22.23.0/win-x64/node.exe','https://nodejs.org/dist/v22.23.0/node-v22.23.0-win-x64.zip')){
 $h=[NodeDocumentProbeHandler]::new()
 MustFail {Get-NodeReleaseDocumentBytes -Uri $url -Handler $h} 'Recusar URI antes do envio'
 Assert ($h.Seen.Count -eq 0) 'URI invalida nao chega ao handler'
 $h.Dispose()
}
foreach($code in @(301,302,303,307,308,206,404,500)){
 $h=[NodeDocumentProbeHandler]::new();$r=Reply $code '' $api;$content=$r.Content;$h.Replies.Enqueue($r)
 MustFail {Get-NodeReleaseDocumentBytes -Uri $asset -Handler $h} 'Somente status200; nunca redirect'
 Assert ($h.Seen.Count -eq 1 -and $content.Disposed) 'Nao seguir redirect; liberar response'
 $h.Dispose()
}
foreach($declared in @($true,$false)){
 $h=[NodeDocumentProbeHandler]::new();$r=Reply 200 'excessivo';if($declared){$r.Content.Headers.ContentLength=9};$content=$r.Content;$h.Replies.Enqueue($r)
 MustFail {Get-NodeReleaseDocumentBytes -Uri $api -MaxBytes 3 -Handler $h} 'Limite do corpo com/sem ContentLength'
 Assert ($content.Disposed -and (-not $declared -or $content.Reads -eq 0)) 'Liberar e nao ler tamanho declarado excessivo'
 $h.Dispose()
}
$h=[NodeDocumentProbeHandler]::new();$h.WaitForCancellation=$true;$watch=[Diagnostics.Stopwatch]::StartNew()
MustFail {Get-NodeReleaseDocumentBytes -Uri $api -TimeoutSeconds 1 -Handler $h} 'Timeout de headers'
Assert ($h.TokenWasCancellable -and $watch.Elapsed.TotalSeconds -lt 10) 'Cancelamento finito no handler'
$h.Dispose()
$h=[NodeDocumentProbeHandler]::new();$r=Reply 200;$blocked=[NodeDocumentBlockingStream]::new();$r.Content.Body=$blocked;$content=$r.Content;$h.Replies.Enqueue($r)
MustFail {Get-NodeReleaseDocumentBytes -Uri $api -TimeoutSeconds 1 -Handler $h} 'Timeout do corpo'
Assert ($blocked.TokenWasCancellable -and $blocked.WasCancelled -and $content.Disposed) 'Cancelar ReadAsync e liberar'
$h.Dispose()
$h=[NodeDocumentProbeHandler]::new()
MustFail {Get-NodeReleaseDocumentBytes -Uri $api -MaxBytes 2097153 -Handler $h} 'Maximo2MiB'
Assert ($h.Seen.Count -eq 0) 'Limite invalido nao envia'
$h.Dispose()
'NODE_DOCUMENT_TRANSPORT_PASS checks='+$script:Checks+'; fake HTTP only; no real download/signature/installation'
