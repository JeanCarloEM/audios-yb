#requires -Version 7
. (Join-Path $PSScriptRoot 'caminhos_cache_node.ps1')
. (Join-Path $PSScriptRoot 'verificacao_candidato_node.ps1')
function Find-VerifiedNodeCacheEntry {
 [CmdletBinding()]
 param([AllowNull()][object]$Root,[AllowNull()][object]$Descriptor,[AllowNull()][object]$Architecture,[AllowNull()][object]$Invoker)
 if($Invoker -isnot [scriptblock]){throw [ArgumentException]::new('Invoker deve ser scriptblock.')}
 $paths=Get-NodeRuntimeCachePaths -Root $Root -Descriptor $Descriptor -Architecture $Architecture
 try{$item=Get-Item -LiteralPath $paths.target_path -Force -ErrorAction Stop}
 catch [Management.Automation.ItemNotFoundException]{return $null}
 if($item -isnot [IO.FileInfo] -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){throw 'Entrada de cache deve ser arquivo regular.'}
 if($item.Length -lt 1 -or $item.Length -gt 134217728){throw 'Tamanho da entrada Node fora do limite.'}
 return Invoke-WithVerifiedNodeCandidate -Path $item.FullName -ExpectedSize $item.Length -ExpectedSha256 $paths.descriptor.release_plan.sha256 -ExpectedVersion $paths.descriptor.release_plan.release_tag -Invoker $Invoker -Action {
  param($metadata,$verifiedPath,$readStream)
  return @{status='verified';target_path=$verifiedPath;version=$metadata.version;descriptor=$paths.descriptor}
 }
}