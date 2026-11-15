#requires -Version 7.0
# Copia somente codigo de producao para fixtures isoladas, mantendo src/.
function Copy-ProductionFixture {
 [CmdletBinding()]
 param([Parameter(Mandatory)][string]$RepositoryRoot,[Parameter(Mandatory)][string]$Destination,[switch]$IncludeMain,[string]$NodeExecutable,[switch]$GuardNetwork)
 $repository=[IO.Path]::GetFullPath($RepositoryRoot);$destinationRoot=[IO.Path]::GetFullPath($Destination)
 $comparison=if($IsWindows){[StringComparison]::OrdinalIgnoreCase}else{[StringComparison]::Ordinal}
 if([string]::Equals($repository,$destinationRoot,$comparison) -or $destinationRoot.StartsWith((Join-Path $repository 'src')+[IO.Path]::DirectorySeparatorChar,$comparison)){throw 'Fixture nao pode sobrescrever o codigo de producao'}
 [void][IO.Directory]::CreateDirectory($destinationRoot)
 $sources=@(Get-ChildItem -LiteralPath (Join-Path $repository 'src') -Recurse -File -Filter '*.ps1')
 if($IncludeMain){$sources+=Get-Item -LiteralPath (Join-Path $repository 'baixar_audios_ytdlp.ps1')}
 foreach($source in $sources){
  if($source.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Fonte redirecionada recusada'}
  $relative=[IO.Path]::GetRelativePath($repository,$source.FullName)
  $target=[IO.Path]::GetFullPath((Join-Path $destinationRoot $relative))
  if(-not $target.StartsWith(($destinationRoot+[IO.Path]::DirectorySeparatorChar),$comparison)){throw 'Copia fora da fixture'}
  [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
  if([IO.File]::Exists($target)){
   if((Get-FileHash -LiteralPath $target).Hash -cne (Get-FileHash -LiteralPath $source.FullName).Hash){throw 'Arquivo preexistente divergente preservado'}
  }else{[IO.File]::Copy($source.FullName,$target,$false)}
 }
 if(-not [string]::IsNullOrWhiteSpace($NodeExecutable)){
  if(-not [IO.Path]::IsPathFullyQualified($NodeExecutable) -or -not [IO.File]::Exists($NodeExecutable)){throw 'Node da fixture deve existir e ser absoluto'}
  $nodePath=Join-Path $destinationRoot 'src/ferramentas/node/runtime_node.ps1'
  $literal="'"+$NodeExecutable.Replace("'","''")+"'"
  $nodeCode='function Resolve-NodeRuntime { param([string]$Root,[string]$CacheRoot); return @{target_path='+$literal+';fixture=$true} }'
  [IO.File]::WriteAllText($nodePath,$nodeCode,[Text.UTF8Encoding]::new($false))
 }
 if($GuardNetwork){
  if(-not $IncludeMain){throw 'GuardNetwork exige copia do principal'}
  $mainPath=Join-Path $destinationRoot 'baixar_audios_ytdlp.ps1'
  $text=[IO.File]::ReadAllText($mainPath);$tokens=$null;$errors=$null
  $ast=[Management.Automation.Language.Parser]::ParseInput($text,[ref]$tokens,[ref]$errors)
  $tries=@($ast.EndBlock.Statements|Where-Object {$_ -is [Management.Automation.Language.TryStatementAst]})
  if($errors.Count -or $tries.Count -ne 1){throw 'Checkpoint principal ambiguo'}
  $guard=[string]::Join([Environment]::NewLine,@(
   'function Get-Info { throw "NETWORK_FORBIDDEN_DISTRIBUTION_FIXTURE" }',
   'function Search-Candidates { throw "NETWORK_FORBIDDEN_DISTRIBUTION_FIXTURE" }',
   'function Invoke-Checked { throw "NETWORK_FORBIDDEN_DISTRIBUTION_FIXTURE" }',''
  ))
  [IO.File]::WriteAllText($mainPath,$text.Insert($tries[0].Extent.StartOffset,$guard),[Text.UTF8Encoding]::new($false))
 }
}
