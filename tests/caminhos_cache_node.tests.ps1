#requires -Version 7
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
. (Join-Path $repo 'src/ferramentas/node/caminhos_cache_node.ps1')
$script:checks=0
function Assert($ok){if(-not $ok){throw 'Focused descriptor check failed'};$script:checks++}
function Reject([scriptblock]$a){$failed=$false;try{$null=& $a}catch{$failed=$true};Assert $failed}
$binaryHash='ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'
foreach($arch in @('X64','X86','Arm64')){
 $asset='win-'+$arch.ToLowerInvariant()+'/node.exe'
 $manifest=$binaryHash+'  '+$asset
 $sha=[Security.Cryptography.SHA256]::Create()
 try{$mh=[BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($manifest))).Replace('-','').ToLowerInvariant()}finally{$sha.Dispose()}
 $plan=@{tool='node';platform='Windows';architecture=$arch;release_tag='v22.23.0';asset_name=$asset;target_name='node.exe';url=('https://nodejs.org/dist/v22.23.0/'+$asset);manifest_url='https://nodejs.org/dist/v22.23.0/SHASUMS256.txt';sha256=$binaryHash}
 $d=@{contract_version=[int]1;manifest=$manifest;release_plan=$plan;metadata_url='https://nodejs.org/dist/index.json';metadata_sha256=('0'*64);manifest_sha256=$mh}
 $paths=Get-NodeRuntimeCachePaths -Root 'C:\cache [probe]\root\..\dados' -Descriptor $d -Architecture $arch
 $expectedEntry='C:\cache [probe]\dados\.node-runtime\v22.23.0-'+$arch.ToLowerInvariant()+'-'+$binaryHash
 Assert ($paths -is [hashtable] -and (($paths.Keys|Sort-Object)-join '|') -ceq 'cache_root|descriptor|entry_root|target_path')
 Assert ($paths.cache_root -ceq 'C:\cache [probe]\dados\.node-runtime' -and $paths.entry_root -ceq $expectedEntry -and $paths.target_path -ceq ($expectedEntry+'\node.exe'))
 Assert ((Get-NodeRuntimeCachePaths -Root 'C:\cache [probe]\root\..\dados' -Descriptor $d -Architecture $arch).target_path -ceq $paths.target_path)
 $r=$paths.descriptor
 Assert ($r.Count -eq 6 -and $r.release_plan.Count -eq 9)
 foreach($k in $plan.Keys){Assert ([string]::Equals($r.release_plan[$k],$plan[$k],[StringComparison]::Ordinal))}
 $bad=$d.Clone();$bad.Remove('contract_version');$bad.Add('CONTRACT_VERSION',[int]1)
 Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $bad -Architecture $arch}
 $bad=$d.Clone();$bad.release_plan=$plan.Clone();$bad.release_plan.Remove('url');$bad.release_plan.Add('URL',$plan.url)
 Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $bad -Architecture $arch}
 $bad=$d.Clone();$bad.release_plan=$plan.Clone();$bad.release_plan.url='https://example.com/node.exe'
 Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $bad -Architecture $arch}
 $bad=$d.Clone();$bad.manifest_sha256=('0'*64)
 Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $bad -Architecture $arch}
 $d.release_plan.url='changed';$d.metadata_url='changed'
 Assert ($r.release_plan.url -ceq ('https://nodejs.org/dist/v22.23.0/'+$asset) -and $r.metadata_url -ceq 'https://nodejs.org/dist/index.json')
}
foreach($badRoot in @($null,42,'',' ','relative','C:relative')){
 Reject {Get-NodeRuntimeCachePaths -Root $badRoot -Descriptor $r -Architecture $r.release_plan.architecture}
}
Reject {Get-NodeRuntimeCachePaths -Root 'C:\cache' -Descriptor $null -Architecture Arm64}
$invalidPlan=$r.Clone();$invalidPlan.release_plan=$r.release_plan.Clone();$invalidPlan.release_plan.sha256=('0'*64)
Reject {Get-NodeRuntimeCachePaths -Root 'C:\cache' -Descriptor $invalidPlan -Architecture Arm64}
Reject {Get-NodeRuntimeCachePaths -Root 'C:\cache' -Descriptor $r -Architecture X64}

'NODE_CACHE_PATHS_PASS checks='+$script:checks+'; lexical paths, three architectures, stable hash key, snapshot; no cache IO or Node execution'

