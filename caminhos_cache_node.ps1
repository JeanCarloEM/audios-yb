#requires -Version 7
. (Join-Path $PSScriptRoot 'descritor_node_validado.ps1')
function Get-NodeRuntimeCachePaths {
 [CmdletBinding()]
 param([AllowNull()][object]$Root,[AllowNull()][object]$Descriptor,[AllowNull()][object]$Architecture)
 if($Root -isnot [string] -or [string]::IsNullOrWhiteSpace($Root) -or -not [IO.Path]::IsPathFullyQualified($Root)){throw [ArgumentException]::new('Root deve ser caminho absoluto nao branco.')}
 $normalizedRoot=[IO.Path]::GetFullPath($Root)
 $package=Copy-ValidatedNodeReleaseDescriptor -Descriptor $Descriptor -Architecture $Architecture
 $plan=$package.release_plan
 $cacheRoot=[IO.Path]::Combine($normalizedRoot,'.node-runtime')
 $entryRoot=[IO.Path]::Combine($cacheRoot,($plan.release_tag+'-'+$plan.architecture.ToLowerInvariant()+'-'+$plan.sha256))
 # Lexical paths only: this function neither accesses the cache nor establishes ownership.
 return @{cache_root=$cacheRoot;entry_root=$entryRoot;target_path=[IO.Path]::Combine($entryRoot,'node.exe');descriptor=$package}
}