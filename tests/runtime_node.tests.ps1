#requires -Version 7
$ErrorActionPreference='Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/ferramentas/node/runtime_node.ps1')
$script:checks=0;$script:calls=0;$script:metadataCalls=0
function Assert($ok,[string]$why){if(-not $ok){throw $why};$script:checks++}
function Reject([scriptblock]$action){$failed=$false;try{$null=& $action}catch{$failed=$true};Assert $failed 'Expected rejection'}
$hash='ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'
Add-Type -TypeDefinition @'
using System; using System.Net; using System.Net.Http; using System.Text;
using System.Collections.Generic; using System.Threading; using System.Threading.Tasks;
public sealed class NodeStartupHandler:HttpMessageHandler {
 public string Manifest="ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad  win-x64/node.exe";
 public readonly List<string> Seen=new List<string>(); public bool Disposed;
 protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage r,CancellationToken t){
  Seen.Add(r.RequestUri.AbsoluteUri); string b;
  if(r.RequestUri.AbsolutePath.EndsWith("index.json")) b="[{\"version\":\"v22.23.0\",\"lts\":\"Synthetic\",\"files\":[\"win-x64-exe\"]}]";
  else if(r.RequestUri.AbsolutePath.EndsWith("SHASUMS256.txt")) b=Manifest;
  else b="abc";
  return Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK){Content=new ByteArrayContent(Encoding.ASCII.GetBytes(b))});
 }
 protected override void Dispose(bool d){Disposed=true;base.Dispose(d);}
}
'@
$script:record=[pscustomobject]@{ProductMajorPart=22;ProductMinorPart=23;ProductBuildPart=0;ProductPrivatePart=0}
function Get-NodeCandidateVersionInfo([string]$Path){$script:metadataCalls++;return $script:record}
$invoker={param($exe,$argv,$seconds)
 $script:calls++
 Assert ($argv.Count -eq 1 -and $argv[0] -ceq '--version' -and $seconds -eq 15) 'Invocation contract'
 Assert ((Get-FileHash -LiteralPath $exe).Hash.ToLowerInvariant() -ceq $hash) 'Hash before invocation'
 $blocked=$false;$writer=$null
 try{$writer=[IO.File]::Open($exe,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)}catch [IO.IOException]{$blocked=$true}finally{if($null -ne $writer){$writer.Dispose()}}
 Assert $blocked 'Lock during invocation'
 return @{code=[int]0;out='v22.23.0';err='';timeout=$false}
}
$work=Join-Path $PSScriptRoot ('.runtime-node-resolver-'+[guid]::NewGuid().ToString('N'));[void][IO.Directory]::CreateDirectory($work)
function CaseRoot([string]$name){$p=Join-Path $work $name;[void][IO.Directory]::CreateDirectory($p);return $p}
$h=[NodeStartupHandler]::new()
try {
 $a=Join-Path $work 'root-node.exe';$b=Join-Path $work 'path-node.exe';[IO.File]::WriteAllText($a,'abcd');[IO.File]::WriteAllText($b,'abc')
 $r=Resolve-NodeRuntime -Root $work -CacheRoot $work -CandidatePaths @($a,$b) -Invoker $invoker -Handler $h
 Assert ($r.status -ceq 'existing' -and $r.target_path -ceq $b -and $r.version -ceq 'v22.23.0') 'Invalid Root candidate must not mask valid PATH candidate'
 Assert ($h.Seen.Count -eq 1 -and $h.Seen[0] -ceq 'https://nodejs.org/dist/v22.23.0/SHASUMS256.txt' -and $script:calls -eq 1) 'Same-version manifest fetched once; unknown bytes never invoked'
 Assert (-not [IO.Directory]::Exists((Join-Path $work '.node-runtime')) -and [IO.File]::ReadAllText($a) -ceq 'abcd') 'Existing runtime needs no installation and preserves foreign file'
 foreach($arch in @('x86','arm64')){
  $h.Manifest=$hash+'  win-'+$arch+'/node.exe'
  $r=Find-VerifiedExistingNodeRuntime -Path $b -Invoker $invoker -Handler $h
  Assert ($r.architecture.ToLowerInvariant() -ceq $arch) 'Architecture selected by official byte hash, not host assumption'
 }
 $h.Manifest=$hash+'  win-x64/node.exe'
 $script:record.ProductMajorPart=21;$before=$h.Seen.Count;$calls=$script:calls
 Assert ($null -eq (Find-VerifiedExistingNodeRuntime -Path $b -Invoker $invoker -Handler $h)) 'Unsupported metadata skipped'
 Assert ($h.Seen.Count -eq $before -and $script:calls -eq $calls) 'Unsupported metadata does not fetch or invoke'
 $script:record.ProductMajorPart=22
 $cache=CaseRoot 'bootstrap'
 $before=$h.Seen.Count
 $first=Resolve-NodeRuntime -Root $cache -CacheRoot $cache -CandidatePaths @() -Invoker $invoker -Handler $h
 Assert ($first.status -ceq 'installed' -and $h.Seen.Count -eq $before+3) 'Missing runtime obtains index, manifest and one binary'
 Assert ($null -ne (Read-NodeCachePointer -CacheRoot $cache)) 'Current cache hint persisted'
 $stamp=[IO.File]::GetLastWriteTimeUtc($first.target_path);$before=$h.Seen.Count
 $second=Resolve-NodeRuntime -Root $cache -CacheRoot $cache -CandidatePaths @() -Invoker $invoker -Handler $h
 Assert ($second.target_path -ceq $first.target_path -and $second.status -ceq 'existing' -and $h.Seen.Count -eq $before+1) 'Verified cached version reused without latest-index or binary download'
 Assert ([IO.File]::GetLastWriteTimeUtc($first.target_path) -eq $stamp) 'Cache reuse does not rewrite binary'
 [IO.File]::WriteAllText($first.target_path,'abcd')
 $recovered=Resolve-NodeRuntime -Root $cache -CacheRoot $cache -CandidatePaths @() -Invoker $invoker -Handler $h
 Assert ($recovered.status -ceq 'installed' -and $recovered.target_path -cne $first.target_path -and [IO.File]::ReadAllText($first.target_path) -ceq 'abcd') 'Corrupt primary cache preserved; bounded recovery location used'
 $before=$h.Seen.Count
 $again=Resolve-NodeRuntime -Root $cache -CacheRoot $cache -CandidatePaths @() -Invoker $invoker -Handler $h
 Assert ($again.target_path -ceq $recovered.target_path -and $h.Seen.Count -eq $before+1) 'Recovery hint is reusable'
 $pointer=Join-Path $cache '.node-runtime/current.json';$foreign='{"schema":"foreign","entry":"../../node.exe","tier":0}'
 [IO.File]::WriteAllText($pointer,$foreign)
 Assert ($null -eq (Read-NodeCachePointer -CacheRoot $cache)) 'Invalid or escaping hint rejected'
 Write-NodeCachePointer -CacheRoot $cache -Runtime $recovered -Tier 1
 Assert ([IO.File]::ReadAllText($pointer) -ceq $foreign) 'Unrecognised pointer preserved'
 $bad=CaseRoot 'invalid'
 Reject {Resolve-NodeRuntime -Root $bad -CandidatePaths @() -Invoker 42 -Handler $h}
 Reject {Resolve-NodeRuntime -Root $bad -CandidatePaths @('a','b','c') -Invoker $invoker -Handler $h}
 Assert (-not [IO.Directory]::Exists((Join-Path $bad '.node-runtime'))) 'Invalid arguments before effects'
 Assert (-not $h.Disposed) 'Borrowed handler preserved'
}finally{$h.Dispose()}
'NODE_RUNTIME_RESOLVER_PASS checks='+$script:checks+'; metadata/HTTP/invoker simulated; owned IO only; '+$work
