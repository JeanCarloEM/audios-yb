#requires -Version 7
$ErrorActionPreference='Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/ferramentas/node/versao_arquivo_node.ps1')
$script:checks=0
function Assert($ok){if(-not $ok){throw 'Node file version hint mismatch'};$script:checks++}
# Independent observed PE metadata: PATH Node22.21.0 and downloaded Node26.13.1.
function Info([int]$major=22,[int]$minor=21,[int]$build=0,[int]$private=0){return [pscustomobject]@{ProductMajorPart=$major;ProductMinorPart=$minor;ProductBuildPart=$build;ProductPrivatePart=$private}}
Assert ((Get-NodeFileVersionHint -VersionInfo (Info)) -ceq 'v22.21.0')
Assert ((Get-NodeFileVersionHint -VersionInfo (Info 26 13 1 0)) -ceq 'v26.13.1')
foreach($invalid in @($null,42,'v22.21.0',[pscustomobject]@{},(Info 21),(Info 22 -1),(Info 22 21 0 1),(Info 10000),(Info 22 10000),(Info 22 21 10000),(Info 22 21 0 -1))){
 Assert ($null -eq (Get-NodeFileVersionHint -VersionInfo $invalid))
}
foreach($field in @('ProductMajorPart','ProductMinorPart','ProductBuildPart','ProductPrivatePart')){
 $missing=Info;$missing.PSObject.Properties.Remove($field)
 Assert ($null -eq (Get-NodeFileVersionHint -VersionInfo $missing))
 $bad=Info;$bad.$field=[long]22
 Assert ($null -eq (Get-NodeFileVersionHint -VersionInfo $bad))
 $bad=Info;$bad.$field='22'
 Assert ($null -eq (Get-NodeFileVersionHint -VersionInfo $bad))
}
$versionRecord=Info;$tag=Get-NodeFileVersionHint -VersionInfo $versionRecord;$versionRecord.ProductMajorPart=99
Assert ($tag -ceq 'v22.21.0')
'NODE_FILE_VERSION_HINT_PASS checks='+$script:checks+'; pure metadata mapping only, not provenance or compatibility attestation; no IO/network/Node'