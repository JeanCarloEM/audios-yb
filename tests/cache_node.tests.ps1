#requires -Version 7
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
. (Join-Path $repo 'src/ferramentas/node/cache_node.ps1')
$script:checks=0;$script:calls=0;$script:wrongVersion=$false
function Assert($ok,[string]$why='Cache read check failed'){if(-not $ok){throw $why};$script:checks++}
function Reject([scriptblock]$a){$failed=$false;try{$null=& $a}catch{$failed=$true};Assert $failed}
$binaryHash='ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'
$manifest=$binaryHash+'  win-x64/node.exe'
$h=[Security.Cryptography.SHA256]::Create()
try{$mh=[BitConverter]::ToString($h.ComputeHash([Text.Encoding]::UTF8.GetBytes($manifest))).Replace('-','').ToLowerInvariant()}finally{$h.Dispose()}
$descriptor=@{contract_version=[int]1;manifest=$manifest;release_plan=(New-NodeReleasePlan -Tag v22.23.0 -Manifest $manifest -Architecture X64);metadata_url='https://nodejs.org/dist/index.json';metadata_sha256=('0'*64);manifest_sha256=$mh}
$work=Join-Path $PSScriptRoot ('.runtime-node-cache-install-'+[guid]::NewGuid().ToString('N'))
if(Test-Path -LiteralPath $work){throw 'Owned test root collision'}
[void][IO.Directory]::CreateDirectory($work)
$paths=Get-NodeRuntimeCachePaths -Root $work -Descriptor $descriptor -Architecture X64
$invoker={
 param($exe,$argv,$seconds)
 $script:calls++
 Assert ($argv.Count -eq 1 -and $argv[0] -ceq '--version' -and $seconds -eq 15) 'Fixed invocation contract'
 Assert ((Get-FileHash -LiteralPath $exe).Hash.ToLowerInvariant() -ceq $binaryHash) 'Invoker only after byte hash'
 $blocked=$false;$writer=$null
 try{$writer=[IO.File]::Open($exe,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)}catch [IO.IOException]{$blocked=$true}finally{if($null -ne $writer){$writer.Dispose()}}
 Assert $blocked 'Read lock must be held during version probe'
 $version=if($script:wrongVersion){'v22.23.1'}else{'v22.23.0'}
 return @{code=[int]0;out=$version;err='';timeout=[bool]$false}
}
Add-Type -TypeDefinition @'
using System;
using System.Net;
using System.Net.Http;
using System.Text;
using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
public sealed class NodeCacheIntegrationHandler : HttpMessageHandler {
 public string Body="abc";
 public bool Disposed;
 public readonly List<string> Seen=new List<string>();
 protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request,CancellationToken token){
  Seen.Add(request.RequestUri.AbsoluteUri);
  return Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK){Content=new ByteArrayContent(Encoding.ASCII.GetBytes(Body))});
 }
 protected override void Dispose(bool disposing){Disposed=true;base.Dispose(disposing);}
}
'@
$h=[NodeCacheIntegrationHandler]::new()
try{
 $first=Get-OrInstallNodeRuntimeCache -Root $work -Descriptor $descriptor -Architecture X64 -Invoker $invoker -Handler $h
 Assert ($first.status -ceq 'installed' -and $first.version -ceq 'v22.23.0' -and $first.target_path -ceq $paths.target_path -and [IO.File]::ReadAllText($paths.target_path) -ceq 'abc') 'Install addressed cache entry'
 Assert ($h.Seen.Count -eq 1 -and $h.Seen[0] -ceq 'https://nodejs.org/dist/v22.23.0/win-x64/node.exe') 'Only binary request, no metadata refetch'
 Assert ($script:calls -eq 1)
 $foreign=Join-Path $paths.entry_root 'foreign.txt';[IO.File]::WriteAllText($foreign,'foreign')
 $stamp=[IO.File]::GetLastWriteTimeUtc($paths.target_path)
 $second=Get-OrInstallNodeRuntimeCache -Root $work -Descriptor $descriptor -Architecture X64 -Invoker $invoker -Handler $h
 Assert ($second.status -ceq 'reused' -and $h.Seen.Count -eq 1 -and $script:calls -eq 2 -and [IO.File]::GetLastWriteTimeUtc($paths.target_path) -eq $stamp -and [IO.File]::ReadAllText($foreign) -ceq 'foreign') 'Reuse without download or rewrite'
 [IO.File]::WriteAllText($paths.target_path,'abcd')
 Reject {Get-OrInstallNodeRuntimeCache -Root $work -Descriptor $descriptor -Architecture X64 -Invoker $invoker -Handler $h}
 Assert ($h.Seen.Count -eq 1 -and $script:calls -eq 2 -and [IO.File]::ReadAllText($paths.target_path) -ceq 'abcd') 'Corrupt cache preserved, no download/invocation'
 $failedRoot=Join-Path $work 'failed-transfer';[void][IO.Directory]::CreateDirectory($failedRoot)
 $failedPaths=Get-NodeRuntimeCachePaths -Root $failedRoot -Descriptor $descriptor -Architecture X64
 $h.Body='abcd'
 Reject {Get-OrInstallNodeRuntimeCache -Root $failedRoot -Descriptor $descriptor -Architecture X64 -Invoker $invoker -Handler $h}
 Assert ($h.Seen.Count -eq 2 -and $script:calls -eq 2 -and @(Get-ChildItem -LiteralPath $failedPaths.entry_root -Force).Count -eq 0) 'Failed transfer leaves no candidate/binary'
 $h.Body='abc'
 $retried=Get-OrInstallNodeRuntimeCache -Root $failedRoot -Descriptor $descriptor -Architecture X64 -Invoker $invoker -Handler $h
 Assert ($retried.status -ceq 'installed' -and $h.Seen.Count -eq 3 -and [IO.File]::ReadAllText($failedPaths.target_path) -ceq 'abc') 'Corrected input reuses stable empty directories'
 $invalidRoot=Join-Path $work 'invalid-input';[void][IO.Directory]::CreateDirectory($invalidRoot)
 Reject {Get-OrInstallNodeRuntimeCache -Root $invalidRoot -Descriptor $null -Architecture X64 -Invoker $invoker -Handler $h}
 Reject {Get-OrInstallNodeRuntimeCache -Root $invalidRoot -Descriptor $descriptor -Architecture X64 -Invoker $null -Handler $h}
 Assert (-not [IO.Directory]::Exists((Join-Path $invalidRoot '.node-runtime')) -and $h.Seen.Count -eq 3 -and $script:calls -eq 3) 'Input validation before effects'
 $occupiedRoot=Join-Path $work 'occupied';[void][IO.Directory]::CreateDirectory($occupiedRoot)
 $occupied=Join-Path $occupiedRoot '.node-runtime';[IO.File]::WriteAllText($occupied,'foreign-cache')
 Reject {Get-OrInstallNodeRuntimeCache -Root $occupiedRoot -Descriptor $descriptor -Architecture X64 -Invoker $invoker -Handler $h}
 Assert ([IO.File]::ReadAllText($occupied) -ceq 'foreign-cache' -and $h.Seen.Count -eq 3) 'Occupied cache path preserved before download'
 Assert (-not $h.Disposed) 'Borrowed HTTP handler preserved'
}finally{$h.Dispose()}
'NODE_CACHE_INSTALL_PASS checks='+$script:checks+'; HTTP/invoker simulated, owned IO only, no real Node/download; '+$work