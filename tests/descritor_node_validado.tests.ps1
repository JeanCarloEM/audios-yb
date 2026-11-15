#requires -Version 7
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
. (Join-Path $repo 'src/ferramentas/node/descritor_node_validado.ps1')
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
 $r=Copy-ValidatedNodeReleaseDescriptor -Descriptor $d -Architecture $arch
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
# Selected reviewed cases from b07a2818 public draft2; architecture rebound to verified fixture.
$baseDesc=$r.Clone();$baseDesc.release_plan=$r.release_plan.Clone();$basePlan=$baseDesc.release_plan.Clone()
Assert ((Copy-ValidatedNodeReleaseDescriptor -Descriptor $baseDesc -Architecture $baseDesc.release_plan.architecture).contract_version -is [int])
Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $null -Architecture $baseDesc.release_plan.architecture}
Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $baseDesc -Architecture $null}
Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor 'string' -Architecture $baseDesc.release_plan.architecture}
$extraKeyDesc=$baseDesc.Clone();$extraKeyDesc.Add('chave_extra','valor')
Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $extraKeyDesc -Architecture $baseDesc.release_plan.architecture}
$missingKeyDesc=$baseDesc.Clone();$missingKeyDesc.Remove('contract_version')
Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $missingKeyDesc -Architecture $baseDesc.release_plan.architecture}
$badContractDesc=$baseDesc.Clone();$badContractDesc.contract_version=[long]1
Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $badContractDesc -Architecture $baseDesc.release_plan.architecture}
$badManifestDesc=$baseDesc.Clone();$badManifestDesc.manifest=123
Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $badManifestDesc -Architecture $baseDesc.release_plan.architecture}
$emptyManifestDesc=$baseDesc.Clone();$emptyManifestDesc.manifest=''
Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $emptyManifestDesc -Architecture $baseDesc.release_plan.architecture}
$badPlanDesc=$baseDesc.Clone();$badPlanDesc.release_plan='string'
Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $badPlanDesc -Architecture $baseDesc.release_plan.architecture}
$badMetaUrlDesc=$baseDesc.Clone();$badMetaUrlDesc.metadata_url='https://example.com/index.json'
Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $badMetaUrlDesc -Architecture $baseDesc.release_plan.architecture}
$badMetaHashLenDesc=$baseDesc.Clone();$badMetaHashLenDesc.metadata_sha256=('0'*63)
Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $badMetaHashLenDesc -Architecture $baseDesc.release_plan.architecture}
$badManifestHashLenDesc=$baseDesc.Clone();$badManifestHashLenDesc.manifest_sha256=('0'*65)
Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $badManifestHashLenDesc -Architecture $baseDesc.release_plan.architecture}
$badPlanValDesc=$baseDesc.Clone();$badPlanValDesc.release_plan=$basePlan.Clone();$badPlanValDesc.release_plan.url=123
Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $badPlanValDesc -Architecture $baseDesc.release_plan.architecture}
$badTagDesc=$baseDesc.Clone();$badTagDesc.release_plan=$basePlan.Clone();$badTagDesc.release_plan.release_tag='v21.0.0'
Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $badTagDesc -Architecture $baseDesc.release_plan.architecture}
$badArchDesc=$baseDesc.Clone();$badArchDesc.release_plan=$basePlan.Clone();$badArchDesc.release_plan.architecture='X86'
Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $badArchDesc -Architecture $baseDesc.release_plan.architecture}
$badHashDesc=$baseDesc.Clone();$badHashDesc.release_plan=$basePlan.Clone();$badHashDesc.release_plan.sha256='0000000000000000000000000000000000000000000000000000000000000000'
Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $badHashDesc -Architecture $baseDesc.release_plan.architecture}
$rejectControl=$false;try{Reject {}}catch{$rejectControl=$true};Assert $rejectControl


# Recompute text hash so these failures exercise the canonical manifest parser.
foreach($invalidManifest in @('invalid',($baseDesc.manifest+"`n"+$baseDesc.manifest))){
 $badManifestCase=$baseDesc.Clone()
 $badManifestCase.release_plan=$baseDesc.release_plan.Clone()
 $badManifestCase.manifest=$invalidManifest
 $hashAlgorithm=[Security.Cryptography.SHA256]::Create()
 try{$badManifestCase.manifest_sha256=[BitConverter]::ToString($hashAlgorithm.ComputeHash([Text.UTF8Encoding]::new($false,$true).GetBytes($invalidManifest))).Replace('-','').ToLowerInvariant()}finally{$hashAlgorithm.Dispose()}
 Reject {Copy-ValidatedNodeReleaseDescriptor -Descriptor $badManifestCase -Architecture $badManifestCase.release_plan.architecture}
}
'NODE_DESCRIPTOR_VALIDATION_PARTIAL_PASS checks='+$script:checks+'; three architectures, ordinal keys, URL/hash rejection, snapshot; full suite pending'

