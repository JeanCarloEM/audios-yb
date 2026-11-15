#requires -Version 7
$ErrorActionPreference='Stop';$repo=Split-Path -Parent $PSScriptRoot;$script:checks=0
function Assert($ok,$why){if(-not $ok){throw $why};$script:checks++}
$t=$null;$e=$null;$ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $repo 'baixar_audios_ytdlp.ps1'),[ref]$t,[ref]$e)
$tries=@($ast.EndBlock.Statements|Where-Object {$_ -is [Management.Automation.Language.TryStatementAst]})
if($e.Count -or $tries.Count -ne 1){throw 'Ambiguous startup'}
$statements=@($tries[0].Body.Statements);$prefix=@()
foreach($s in $statements){
 if($s -is [Management.Automation.Language.AssignmentStatementAst] -and $s.Left.Extent.Text -ceq '$script:AuthArgs'){break}
 $prefix+=$s.Extent.Text
}
$script:Root=$repo;$work=Join-Path $PSScriptRoot ('.runtime-node-startup-'+[guid]::NewGuid().ToString('N'))
$script:Out=Join-Path $work 'output';$script:Control=Join-Path $script:Out '.controle'
$script:resolved=0;$script:verified=0;$Interativo=$false;$NaoInterativo=$false
function Resolve-ScriptTools([string]$Root,[switch]$BootstrapYtdlp,[switch]$BootstrapFfmpeg,[switch]$BootstrapNode,[string]$NodeCacheRoot){
 Assert ($Root -ceq $repo -and $BootstrapYtdlp -and $BootstrapFfmpeg -and $BootstrapNode) 'Startup enables all required bootstraps'
 Assert ($NodeCacheRoot -ceq $script:Out -and [IO.Directory]::Exists($NodeCacheRoot)) 'Node cache uses output path after write preflight'
 $script:resolved++
 return @{Exe='yt-dlp';Ffmpeg='ffmpeg';Ffprobe='ffprobe';Node='C:\verified\node.exe';NodeRuntime=@{version='v22.23.0'}}
}
function Test-ScriptTools([hashtable]$Tools){$script:verified++;return @{Exe='mock';Ffmpeg='mock';Ffprobe='mock'}}
function Invoke-Ytdlp {throw 'Startup must not execute Node again through generic runner'}
. ([scriptblock]::Create(($prefix -join "`n")))
Assert ($script:resolved -eq 1 -and $script:verified -eq 1) 'One resolution and tools validation'
Assert (($script:JsArgs -join '|') -ceq '--js-runtimes|node:C:\verified\node.exe') 'Verified Node reaches yt-dlp arguments'
Assert ($NaoInterativo -and -not (Test-Path -LiteralPath (Join-Path $script:Control 'estado.json'))) 'Startup stops before CSV/batch state'
'NODE_STARTUP_PASS checks='+$script:checks+'; actual AST startup prefix, output IO, dependency mocks; no batch/network/binary'
