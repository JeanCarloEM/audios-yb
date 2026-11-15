#requires -Version 7
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
. (Join-Path $repo 'src/ferramentas/node/reuso_cache_node.ps1')
$script:checks=0;$script:calls=0;$script:wrongVersion=$false
function Assert($ok,[string]$why='Cache read check failed'){if(-not $ok){throw $why};$script:checks++}
function Reject([scriptblock]$a){$failed=$false;try{$null=& $a}catch{$failed=$true};Assert $failed}
$binaryHash='ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'
$manifest=$binaryHash+'  win-x64/node.exe'
$h=[Security.Cryptography.SHA256]::Create()
try{$mh=[BitConverter]::ToString($h.ComputeHash([Text.Encoding]::UTF8.GetBytes($manifest))).Replace('-','').ToLowerInvariant()}finally{$h.Dispose()}
$descriptor=@{contract_version=[int]1;manifest=$manifest;release_plan=(New-NodeReleasePlan -Tag v22.23.0 -Manifest $manifest -Architecture X64);metadata_url='https://nodejs.org/dist/index.json';metadata_sha256=('0'*64);manifest_sha256=$mh}
$work=Join-Path $PSScriptRoot ('.runtime-node-cache-read-'+[guid]::NewGuid().ToString('N'))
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
$r=Find-VerifiedNodeCacheEntry -Root $work -Descriptor $descriptor -Architecture X64 -Invoker $invoker
Assert ($null -eq $r -and $script:calls -eq 0 -and -not [IO.Directory]::Exists($paths.cache_root)) 'Missing cache has no side effects'
[void][IO.Directory]::CreateDirectory($paths.entry_root)
[IO.File]::WriteAllText($paths.target_path,'abc')
$foreign=Join-Path $paths.entry_root 'foreign.txt';[IO.File]::WriteAllText($foreign,'foreign')
$stamp=[IO.File]::GetLastWriteTimeUtc($paths.target_path)
foreach($attempt in 1..2){
 $r=Find-VerifiedNodeCacheEntry -Root $work -Descriptor $descriptor -Architecture X64 -Invoker $invoker
 Assert ($r.status -ceq 'verified' -and $r.version -ceq 'v22.23.0' -and $r.target_path -ceq $paths.target_path -and $r.descriptor.metadata_url -ceq 'https://nodejs.org/dist/index.json') 'Verified cache receipt'
 Assert ([IO.File]::GetLastWriteTimeUtc($paths.target_path) -eq $stamp -and [IO.File]::ReadAllText($foreign) -ceq 'foreign') 'Reuse is read only'
}
Assert ($script:calls -eq 2)
[IO.File]::WriteAllText($paths.target_path,'abcd')
Reject {Find-VerifiedNodeCacheEntry -Root $work -Descriptor $descriptor -Architecture X64 -Invoker $invoker}
Assert ($script:calls -eq 2 -and [IO.File]::ReadAllText($paths.target_path) -ceq 'abcd') 'Wrong hash preserved; no invocation'
[IO.File]::WriteAllText($paths.target_path,'')
Reject {Find-VerifiedNodeCacheEntry -Root $work -Descriptor $descriptor -Architecture X64 -Invoker $invoker}
Assert ($script:calls -eq 2) 'Empty file rejected before invocation'
[IO.File]::WriteAllText($paths.target_path,'abc');$script:wrongVersion=$true
Reject {Find-VerifiedNodeCacheEntry -Root $work -Descriptor $descriptor -Architecture X64 -Invoker $invoker}
$script:wrongVersion=$false
Assert ($script:calls -eq 3 -and [IO.File]::ReadAllText($paths.target_path) -ceq 'abc') 'Wrong version preserved'
[IO.File]::Delete($paths.target_path);[void][IO.Directory]::CreateDirectory($paths.target_path)
Reject {Find-VerifiedNodeCacheEntry -Root $work -Descriptor $descriptor -Architecture X64 -Invoker $invoker}
Assert ([IO.Directory]::Exists($paths.target_path) -and [IO.File]::ReadAllText($foreign) -ceq 'foreign') 'Directory and foreign data preserved'
Reject {Find-VerifiedNodeCacheEntry -Root $work -Descriptor $null -Architecture X64 -Invoker $invoker}
Reject {Find-VerifiedNodeCacheEntry -Root $work -Descriptor $descriptor -Architecture X64 -Invoker $null}
'NODE_CACHE_READ_PASS checks='+$script:checks+'; hash/version/lock validated, invoker simulated, no Node/network/install; '+$work