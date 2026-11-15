#requires -Version 7
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
. (Join-Path $repo 'src/ferramentas/node/diretorios_cache_node.ps1')
$script:checks=0;$script:calls=0;$script:wrongVersion=$false
function Assert($ok,[string]$why='Cache read check failed'){if(-not $ok){throw $why};$script:checks++}
function Reject([scriptblock]$a){$failed=$false;try{$null=& $a}catch{$failed=$true};Assert $failed}
$binaryHash='ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'
$manifest=$binaryHash+'  win-x64/node.exe'
$h=[Security.Cryptography.SHA256]::Create()
try{$mh=[BitConverter]::ToString($h.ComputeHash([Text.Encoding]::UTF8.GetBytes($manifest))).Replace('-','').ToLowerInvariant()}finally{$h.Dispose()}
$descriptor=@{contract_version=[int]1;manifest=$manifest;release_plan=(New-NodeReleasePlan -Tag v22.23.0 -Manifest $manifest -Architecture X64);metadata_url='https://nodejs.org/dist/index.json';metadata_sha256=('0'*64);manifest_sha256=$mh}
$work=Join-Path $PSScriptRoot ('.runtime-node-cache-dir-'+[guid]::NewGuid().ToString('N'))
if(Test-Path -LiteralPath $work){throw 'Owned test root collision'}
[void][IO.Directory]::CreateDirectory($work)
$paths=Get-NodeRuntimeCachePaths -Root $work -Descriptor $descriptor -Architecture X64
$result=Initialize-NodeRuntimeCacheDirectory -Root $work -Descriptor $descriptor -Architecture X64
Assert ($result.target_path -ceq $paths.target_path -and [IO.Directory]::Exists($paths.cache_root) -and [IO.Directory]::Exists($paths.entry_root)) 'Creates only addressed directories'
Assert (-not [IO.File]::Exists($paths.target_path) -and @(Get-ChildItem -LiteralPath $paths.entry_root -Force).Count -eq 0) 'No runtime binary or marker created'
$foreign=Join-Path $paths.entry_root 'foreign.txt';[IO.File]::WriteAllText($foreign,'foreign')
$again=Initialize-NodeRuntimeCacheDirectory -Root $work -Descriptor $descriptor -Architecture X64
Assert ($again.entry_root -ceq $result.entry_root -and [IO.File]::ReadAllText($foreign) -ceq 'foreign' -and @(Get-ChildItem -LiteralPath $paths.entry_root -Force).Count -eq 1) 'Repeated initialization preserves contents'
$descriptor.metadata_url='changed'
Assert ($result.descriptor.metadata_url -ceq 'https://nodejs.org/dist/index.json') 'Returned snapshot independent'
$descriptor=$result.descriptor
function Case-Root([string]$name){$p=Join-Path $work $name;[void][IO.Directory]::CreateDirectory($p);return $p}
$badRoot=Case-Root 'bad-descriptor'
Reject {Initialize-NodeRuntimeCacheDirectory -Root $badRoot -Descriptor $null -Architecture X64}
Assert (-not [IO.Directory]::Exists((Join-Path $badRoot '.node-runtime'))) 'Descriptor validation before directory effects'
$rootFile=Join-Path $work 'root-file';[IO.File]::WriteAllText($rootFile,'foreign-root')
Reject {Initialize-NodeRuntimeCacheDirectory -Root $rootFile -Descriptor $descriptor -Architecture X64}
Assert ([IO.File]::ReadAllText($rootFile) -ceq 'foreign-root') 'Root file preserved'
$occupiedRoot=Case-Root 'occupied-cache'
$occupiedCache=Join-Path $occupiedRoot '.node-runtime';[IO.File]::WriteAllText($occupiedCache,'foreign-cache')
Reject {Initialize-NodeRuntimeCacheDirectory -Root $occupiedRoot -Descriptor $descriptor -Architecture X64}
Assert ([IO.File]::ReadAllText($occupiedCache) -ceq 'foreign-cache') 'Cache root collision preserved'
$occupiedRoot=Case-Root 'occupied-entry'
$occupied=Get-NodeRuntimeCachePaths -Root $occupiedRoot -Descriptor $descriptor -Architecture X64
[void][IO.Directory]::CreateDirectory($occupied.cache_root);[IO.File]::WriteAllText($occupied.entry_root,'foreign-entry')
Reject {Initialize-NodeRuntimeCacheDirectory -Root $occupiedRoot -Descriptor $descriptor -Architecture X64}
Assert ([IO.File]::ReadAllText($occupied.entry_root) -ceq 'foreign-entry') 'Entry collision preserved'
$missingRoot=Join-Path $work 'missing-root'
Reject {Initialize-NodeRuntimeCacheDirectory -Root $missingRoot -Descriptor $descriptor -Architecture X64}
Assert (-not [IO.Directory]::Exists($missingRoot)) 'Does not create caller root'
'NODE_CACHE_DIRECTORY_PASS checks='+$script:checks+'; directory IO only under owned test root; no Node/network/install; '+$work