#requires -Version 7
. (Join-Path $PSScriptRoot 'caminhos_cache_node.ps1')
function Initialize-NodeRuntimeCacheDirectory {
 [CmdletBinding()]
 param([AllowNull()][object]$Root,[AllowNull()][object]$Descriptor,[AllowNull()][object]$Architecture)
 $paths=Get-NodeRuntimeCachePaths -Root $Root -Descriptor $Descriptor -Architecture $Architecture
 $rootItem=Get-Item -LiteralPath ([IO.Path]::GetDirectoryName($paths.cache_root)) -Force -ErrorAction Stop
 if($rootItem -isnot [IO.DirectoryInfo] -or ($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){throw 'Root deve ser diretorio regular existente.'}
 foreach($path in @($paths.cache_root,$paths.entry_root)){
  try{$entry=Get-Item -LiteralPath $path -Force -ErrorAction Stop}
  catch [Management.Automation.ItemNotFoundException]{
   [void][IO.Directory]::CreateDirectory($path)
   $entry=Get-Item -LiteralPath $path -Force -ErrorAction Stop
  }
  if($entry -isnot [IO.DirectoryInfo] -or ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){throw 'Caminho de cache ocupado por arquivo ou link; preservado.'}
 }
 return $paths
}