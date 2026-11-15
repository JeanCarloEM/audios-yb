#requires -Version 7.0
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
. (Join-Path $repo 'src/plataforma/windows/comando_elevacao.ps1')
$tokens=$null;$errors=$null;$main=[Management.Automation.Language.Parser]::ParseFile((Join-Path $repo 'baixar_audios_ytdlp.ps1'),[ref]$tokens,[ref]$errors)
if($errors.Count){throw 'AST principal invalida'}
$fn=@($main.FindAll({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -ceq 'Invoke-Ytdlp'},$true))
if($fn.Count -ne 1){throw 'Invoker nao unico'}
$h=[Security.Cryptography.SHA256]::Create()
try{$hash=[BitConverter]::ToString($h.ComputeHash([Text.Encoding]::UTF8.GetBytes($fn[0].Extent.Text))).Replace('-','')}finally{$h.Dispose()}
if($hash -cne 'D920FC22148930960DA1553742C1216F77F2E7AC381AF3AC847DD6D1DC94EDD4'){throw 'Invoker nao revisado'}
. ([scriptblock]::Create($fn[0].Extent.Text))
$script:Root=Join-Path $PSScriptRoot 'fixtures/elevation-child/success'
$checks=0
function Assert($ok,$why){if(!$ok){throw $why};$script:checks++}
$expected=@{Csv=('D:\dados ''aspas'' & ` $literal 日本語'+"`nlinha");Destino='D:\áudios 日本語';NaoInterativo=[Management.Automation.SwitchParameter]::new($false);LarguraTrack=$null;MaxTentativas=[int]3;Metatags=[Management.Automation.SwitchParameter]::new($true);ErrorAction=[Management.Automation.ActionPreference]::Stop}
$data=New-ElevationCommandData -ScriptRoot $script:Root -BoundParameters $expected
$run=Invoke-Ytdlp -Arguments $data.argument_list -Executable 'C:\Program Files\PowerShell\7\pwsh.exe' -TimeoutSeconds 10
Assert ($run.code -eq 0 -and $run.timeout -eq $false) 'Filho deve terminar com sucesso'
Assert ([string]::IsNullOrWhiteSpace($run.err)) 'Stderr deve estar vazio'
$actual=$run.out | ConvertFrom-Json
Assert ($actual.Csv -ceq $expected.Csv -and $actual.Destino -ceq $expected.Destino) 'Strings metachar/Unicode preservadas'
Assert ($actual.NaoInterativo -is [bool] -and $actual.NaoInterativo -eq $false -and $actual.Metatags -is [bool] -and $actual.Metatags -eq $true) 'Switch false/true preservados'
Assert ($actual.PSObject.Properties.Name -contains 'LarguraTrack' -and $null -eq $actual.LarguraTrack -and $actual.MaxTentativas -eq 3 -and $actual.MaxTentativasType -ceq 'System.Int32') 'Nullable e Int32 no binding canonico'
Assert ($actual.ErrorAction -ceq 'Stop') 'Common parameter ErrorAction preservado'
Write-Output "ELEVATION_CHILD_BINDING_PASS checks=$checks; children=1; facts=simulated; fixtures=persistent; main_body=stub"
