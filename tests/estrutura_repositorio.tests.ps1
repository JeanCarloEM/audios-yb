#requires -Version 7.0
param([string]$Baseline='73d2f04')
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
$git=(Get-Command git -CommandType Application -ErrorAction Stop|Select-Object -First 1).Source
$OutputEncoding=[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
function Git-Text([string[]]$Arguments){
 $lines=@(& $git -C $repo @Arguments 2>$null)
 if($LASTEXITCODE -ne 0){throw 'Leitura da fonte Git falhou'}
 return ($lines -join [char]10).TrimStart([char]0xFEFF)
}
$rootScripts=@(Get-ChildItem -LiteralPath $repo -File|Where-Object Extension -in @('.ps1','.psm1','.psd1'))
if($rootScripts.Count -ne 1 -or $rootScripts[0].Name -cne 'baixar_audios_ytdlp.ps1'){throw 'Raiz deve conter somente o principal'}
$production=@($rootScripts)+@(Get-ChildItem -LiteralPath (Join-Path $repo 'src') -Recurse -File -Filter '*.ps1')
$byName=@{}
foreach($file in $production){
 if($byName.ContainsKey($file.Name)){throw ('Nome duplicado: '+$file.Name)}
 $byName[$file.Name]=$file.FullName
}
$beforePaths=@((Git-Text @('ls-tree','-r','--name-only',$Baseline)) -split '\r?\n'|Where-Object {$_ -like '*.ps1' -and ($_ -notmatch '/' -or $_ -clike 'src/*')})
if($beforePaths.Count -ne $production.Count){throw 'Inventario de producao mudou'}
$names=@($byName.Keys|Sort-Object Length -Descending|ForEach-Object {[regex]::Escape($_)})
$paths=[regex]::new(('(?<![A-Za-z0-9_$\\/])(?:[A-Za-z0-9_.-]+[\\/])*(?<file>'+($names -join '|')+')(?![A-Za-z0-9_])'))
function Normalize-Code([string]$Text){
 $v=$paths.Replace($Text,[Text.RegularExpressions.MatchEvaluator]{param($m)$m.Groups['file'].Value})
 return $v.Replace(([string][char]13+[char]10),([string][char]10)).TrimStart([char]0xFEFF).TrimEnd([char]13,[char]10)
}
foreach($oldPath in $beforePaths){
 $name=[IO.Path]::GetFileName($oldPath)
 if(-not $byName.ContainsKey($name)){throw ('Modulo perdido: '+$name)}
 $before=Git-Text @('show',($Baseline+':'+$oldPath))
 $after=[IO.File]::ReadAllText($byName[$name])
 if((Normalize-Code $before) -cne (Normalize-Code $after)){throw ('Codigo mudou alem dos paths: '+$name)}
 $tokens=$null;$errors=$null
 [void][Management.Automation.Language.Parser]::ParseInput($after,[ref]$tokens,[ref]$errors)
 if($errors.Count){throw ('Sintaxe invalida: '+$name)}
}
$join=[regex]::new('Join-Path\s+(?:-Path\s+)?(?<base>\$PSScriptRoot|\$moduleRoot|\$script:Root)\s+(?:-ChildPath\s+)?[''"](?<relative>[^''"]+\.ps1)[''"]')
$direct=[regex]::new('\.\s+\$PSScriptRoot[\\/](?<relative>[A-Za-z0-9_./\\-]+\.ps1)')
$count=0
foreach($file in $production){
 $text=[IO.File]::ReadAllText($file.FullName)
 foreach($m in $join.Matches($text)){
  if($m.Groups['base'].Value -ceq '$script:Root' -and $file.Name -cne 'baixar_audios_ytdlp.ps1'){continue}
  $base=if($m.Groups['base'].Value -ceq '$script:Root'){$repo}else{$file.DirectoryName}
  $target=[IO.Path]::GetFullPath((Join-Path $base $m.Groups['relative'].Value));$name=[IO.Path]::GetFileName($target)
  if(-not $byName.ContainsKey($name) -or -not [string]::Equals($target,$byName[$name],[StringComparison]::OrdinalIgnoreCase) -or -not [IO.File]::Exists($target)){throw ('Import nao canonico: '+$file.Name+' -> '+$target)}
  $count++
 }
 foreach($m in $direct.Matches($text)){
  $target=[IO.Path]::GetFullPath((Join-Path $file.DirectoryName $m.Groups['relative'].Value));$name=[IO.Path]::GetFileName($target)
  if(-not $byName.ContainsKey($name) -or -not [string]::Equals($target,$byName[$name],[StringComparison]::OrdinalIgnoreCase)){throw 'Import direto nao canonico'}
  $count++
 }
}
"STRUCTURE_SOURCE_EQUIVALENCE_PASS modules=$($production.Count) imports=$count baseline=$Baseline root_scripts=1"
