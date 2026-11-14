#requires -Version 7
. (Join-Path $PSScriptRoot 'reuso_cache_node.ps1')
. (Join-Path $PSScriptRoot 'diretorios_cache_node.ps1')
. (Join-Path $PSScriptRoot 'instalacao_node.ps1')
function Get-OrInstallNodeRuntimeCache {
 [CmdletBinding()]
 param([AllowNull()][object]$Root,[AllowNull()][object]$Descriptor,[AllowNull()][object]$Architecture,[AllowNull()][object]$Invoker,[Net.Http.HttpMessageHandler]$Handler=$null)
 if(-not $IsWindows){throw [PlatformNotSupportedException]::new('Cache Node disponivel somente para Windows nesta etapa.')}
 if($Invoker -isnot [scriptblock]){throw [ArgumentException]::new('Invoker deve ser scriptblock.')}
 $paths=Get-NodeRuntimeCachePaths -Root $Root -Descriptor $Descriptor -Architecture $Architecture
 $existing=Find-VerifiedNodeCacheEntry -Root $Root -Descriptor $paths.descriptor -Architecture $Architecture -Invoker $Invoker
 if($null -ne $existing){return @{status='reused';target_path=$existing.target_path;version=$existing.version;descriptor=$existing.descriptor}}
 $prepared=Initialize-NodeRuntimeCacheDirectory -Root $Root -Descriptor $paths.descriptor -Architecture $Architecture
 $installed=Install-NodeDependency -Root $prepared.entry_root -Descriptor $prepared.descriptor -Architecture $Architecture -Invoker $Invoker -Handler $Handler
 return @{status='installed';target_path=$installed.publication.target_path;version=$installed.version;descriptor=$prepared.descriptor}
}