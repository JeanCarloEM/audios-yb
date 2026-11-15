#requires -Version 7.0
using namespace System.Management.Automation.Language
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src/plataforma/windows/comando_elevacao.ps1')
. (Join-Path $PSScriptRoot '..\src/plataforma/windows/leitura_parametros_elevacao.ps1')
$checks = 0
$failures = 0
function Assert-True {
    param([bool]$cond, [string]$msg)
    $script:checks++
    if (-not $cond) { $script:failures++; throw "FALHA: $msg" }
}
function Assert-Equal {
    param($a, $b, [string]$msg)
    $script:checks++
    if ($a -ne $b) { $script:failures++; throw "FALHA: $msg" }
}
function MustReject([scriptblock]$action){$failed=$false;try{$null=& $action}catch{$failed=$true};Assert-True $failed 'Entrada invalida deve falhar'}
MustReject { New-ElevationCommandData -ScriptRoot $null -BoundParameters @{} }
MustReject { New-ElevationCommandData -ScriptRoot 42 -BoundParameters @{} }
MustReject { New-ElevationCommandData -ScriptRoot '' -BoundParameters @{} }
MustReject { New-ElevationCommandData -ScriptRoot 'relative\path' -BoundParameters @{} }
MustReject { New-ElevationCommandData -ScriptRoot 'C:\test' -BoundParameters $null }
MustReject { New-ElevationCommandData -ScriptRoot 'C:\test' -BoundParameters @() }
$result = New-ElevationCommandData -ScriptRoot 'C:\test' -BoundParameters @{}
Assert-Equal $result.Count 3 'tem 3 chaves'
Assert-True ($result.ContainsKey('encoded_command')) 'encoded_command presente'
Assert-True ($result.ContainsKey('argument_list')) 'argument_list presente'
Assert-True ($result.ContainsKey('argument_char_count')) 'argument_char_count presente'
Assert-Equal $result.argument_list.Count 5 'argument_list tem 5 elementos'
Assert-Equal $result.argument_list[0] '-NoLogo' 'argument_list[0]'
Assert-Equal $result.argument_list[1] '-NoProfile' 'argument_list[1]'
Assert-Equal $result.argument_list[2] '-NonInteractive' 'argument_list[2]'
Assert-Equal $result.argument_list[3] '-EncodedCommand' 'argument_list[3]'
Assert-Equal $result.argument_list[4] $result.encoded_command 'argument_list[4] == encoded_command'
$computedCount = ($result.argument_list -join ' ').Length
Assert-Equal $result.argument_char_count $computedCount 'argument_char_count exato'
$bytes = [Convert]::FromBase64String($result.encoded_command)
$bootstrap = [Text.Encoding]::Unicode.GetString($bytes)
$errors = $null
$ast = [Parser]::ParseInput($bootstrap, [ref]$null, [ref]$errors)
Assert-Equal $errors.Count 0 'AST sem erros'
Assert-True (-not ($bootstrap -match '\$\{[^}]+\}')) 'sem interpolação'
Assert-True ([bool]($bootstrap -match '\$encodedRoot\s*=')) 'tem encodedRoot'
Assert-True ([bool]($bootstrap -match '\$payload\s*=')) 'tem payload'
Assert-True (-not ($bootstrap -match 'C:\\test')) 'sem ScriptRoot original'
$match = $bootstrap -match '\$encodedRoot\s*=\s*"([^"]+)"'
Assert-True $match 'encodedRoot literal encontrado'
$encodedRoot = $matches[1]
$decodedRoot = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($encodedRoot))
Assert-Equal $decodedRoot 'C:\test' 'raiz decodificada'
$match = $bootstrap -match '\$payload\s*=\s*"([^"]+)"'
Assert-True $match 'payload literal encontrado'
$encodedPayload = $matches[1]
$decodedPayload = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($encodedPayload))
$envelope = [Management.Automation.PSSerializer]::Deserialize($decodedPayload)
Assert-Equal $envelope.version 1 'version = 1'
Assert-Equal $envelope.parameters.Count 0 'parameters.Count = 0'
$result = New-ElevationCommandData -ScriptRoot "C:\test's path" -BoundParameters @{}
Assert-Equal $result.argument_list.Count 5 'suporta aspas simples'
$result = New-ElevationCommandData -ScriptRoot 'C:\test"path' -BoundParameters @{}
Assert-Equal $result.argument_list.Count 5 'suporta aspas duplas'
$result = New-ElevationCommandData -ScriptRoot "C:\test`$path" -BoundParameters @{}
Assert-Equal $result.argument_list.Count 5 'suporta crase'
$result = New-ElevationCommandData -ScriptRoot "C:\тест" -BoundParameters @{}
Assert-Equal $result.argument_list.Count 5 'suporta Unicode'
$complexRoot='D:\raiz ''com aspas'' & `$literal 日本語'
$params=@{Csv=('x'*20000);Nada=$null;Bool=$false;Switch=[Management.Automation.SwitchParameter]::new($false)}
$result=New-ElevationCommandData -ScriptRoot $complexRoot -BoundParameters $params
$bytes = [Convert]::FromBase64String($result.encoded_command)
$bootstrap = [Text.Encoding]::Unicode.GetString($bytes)
Assert-True ($result.argument_char_count -gt 32767) 'Argumentos grandes sem truncar'
Assert-Equal $result.argument_char_count ($result.argument_list -join ' ').Length 'Contagem grande exata'
$tokens=$null;$errors=$null;$ast=[Parser]::ParseInput($bootstrap,[ref]$tokens,[ref]$errors)
Assert-Equal $errors.Count 0 'AST grande valido'
$assignments = $ast.FindAll({ $args[0] -is [AssignmentStatementAst] }, $true)
$encodedRootAst = $assignments | Where-Object { $_.Left.VariablePath.UserPath -eq 'encodedRoot' }
$payloadAst = $assignments | Where-Object { $_.Left.VariablePath.UserPath -eq 'payload' }
Assert-True ($null -ne $encodedRootAst) 'AST contém $encodedRoot AssignmentStatementAst'
Assert-True ($null -ne $payloadAst) 'AST contém $payload AssignmentStatementAst'
$encodedRootLiteral = $encodedRootAst.Right.FindAll({ $args[0] -is [StringConstantExpressionAst] }, $true)[0].Value
$payloadLiteral = $payloadAst.Right.FindAll({ $args[0] -is [StringConstantExpressionAst] }, $true)[0].Value
Assert-True ($encodedRootLiteral -match '^[A-Za-z0-9+/]*={0,2}$') 'encodedRoot é Base64 válido'
Assert-True ($payloadLiteral -match '^[A-Za-z0-9+/]*={0,2}$') 'payload é Base64 válido'
Assert-True ($result.argument_list -is [string[]] -and $result.argument_char_count -is [int]) 'Tipos do contrato'
Assert-True (@($encodedRootAst.Right.FindAll({$args[0] -is [StringConstantExpressionAst]},$true)).Count -eq 1) 'Uma raiz literal'
Assert-True (@($payloadAst.Right.FindAll({$args[0] -is [StringConstantExpressionAst]},$true)).Count -eq 1) 'Um payload literal'
Assert-Equal ([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($encodedRootLiteral))) $complexRoot 'Raiz metachar preservada'
$round=ConvertFrom-ElevationParameterPayload -Payload $payloadLiteral
Assert-True ($round.Count -eq 4 -and $round.Csv -ceq ('x'*20000) -and $null -eq $round.Nada -and $round.Bool -is [bool] -and $round.Bool -eq $false -and $round.Switch -is [Management.Automation.SwitchParameter] -and !$round.Switch.IsPresent) 'Roundtrip literal grande e tipos'
Assert-True (!$bootstrap.Contains($complexRoot) -and !$bootstrap.Contains($params.Csv)) 'Dados fora do codigo'
$special=@{Csv='aspas '' & ` $literal 日本語';Nada=$null;Bool=$false;Switch=[Management.Automation.SwitchParameter]::new($false)}
$specialData=New-ElevationCommandData -ScriptRoot $complexRoot -BoundParameters $special
$tokens=$null;$errors=$null;$specialAst=[Parser]::ParseInput([Text.Encoding]::Unicode.GetString([Convert]::FromBase64String($specialData.encoded_command)),[ref]$tokens,[ref]$errors)
Assert-Equal $errors.Count 0 'AST metachar valido'
$payloadNode=$specialAst.FindAll({$args[0] -is [AssignmentStatementAst] -and $args[0].Left.VariablePath.UserPath -ceq 'payload'},$true)
$specialRound=ConvertFrom-ElevationParameterPayload ($payloadNode[0].Right.FindAll({$args[0] -is [StringConstantExpressionAst]},$true)[0].Value)
Assert-Equal $specialRound.Csv $special.Csv 'Csv metachar preservado'
MustReject { New-ElevationCommandData -ScriptRoot 'C:\test' -BoundParameters @{'bad key'=1} }
MustReject { New-ElevationCommandData -ScriptRoot 'C:\test' -BoundParameters @{Bad=[long]1} }
Write-Output "ELEVATION_COMMAND_DATA_PASS checks=$checks; sem execucao de bootstrap/processo/UAC"
if ($failures -gt 0) { exit 1 }
exit 0
