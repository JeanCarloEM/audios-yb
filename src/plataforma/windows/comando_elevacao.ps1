#requires -Version 7.0
using namespace System.Management.Automation.Language
. (Join-Path $PSScriptRoot 'parametros_elevacao.ps1')

function New-ElevationCommandData {
    [CmdletBinding()]
    param(
        [AllowNull()][object]$ScriptRoot,
        [AllowNull()][object]$BoundParameters
    )

    if ($null -eq $ScriptRoot) {
        throw "ScriptRoot não pode ser nulo."
    }
    if ($ScriptRoot -isnot [string]) {
        throw "ScriptRoot deve ser string."
    }
    if ([string]::IsNullOrEmpty($ScriptRoot)) {
        throw "ScriptRoot não pode ser vazio."
    }
    if (-not [System.IO.Path]::IsPathFullyQualified($ScriptRoot)) {
        throw "ScriptRoot deve ser um caminho absoluto."
    }

    if ($null -eq $BoundParameters) {
        throw "BoundParameters não pode ser nulo."
    }
    if ($BoundParameters -isnot [System.Collections.IDictionary]) {
        throw "BoundParameters deve ser um IDictionary."
    }

    $payload = ConvertTo-ElevationParameterPayload -BoundParameters $BoundParameters
    $root = $ScriptRoot
    $rootBytes = [Text.Encoding]::UTF8.GetBytes($root)
    $encodedRoot = [Convert]::ToBase64String($rootBytes)

    $bootstrap = @'
$encodedRoot = "{0}"
$payload = "{1}"
$root = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($encodedRoot))
$ErrorActionPreference = 'Stop'
. (Join-Path $root 'src/plataforma/windows/elevacao_windows.ps1')
if (-not (Get-WindowsElevationFacts).is_elevated) {
    throw "Elevação não obtida."
}
. (Join-Path $root 'src/plataforma/windows/leitura_parametros_elevacao.ps1')
$parameters = ConvertFrom-ElevationParameterPayload $payload
&(Join-Path $root 'baixar_audios_ytdlp.ps1') @parameters
if (-not $?) { exit 1 } else { exit 0 }
'@
    $bootstrap = $bootstrap.Replace('{0}', $encodedRoot).Replace('{1}', $payload)

    $bootstrapBytes = [Text.Encoding]::Unicode.GetBytes($bootstrap)
    $encodedCommand = [Convert]::ToBase64String($bootstrapBytes)

    [string[]]$argumentList = @('-NoLogo', '-NoProfile', '-NonInteractive', '-EncodedCommand', $encodedCommand)
    $argumentCharCount = ($argumentList -join ' ').Length

    return @{
        encoded_command = $encodedCommand
        argument_list = $argumentList
        argument_char_count = $argumentCharCount
    }
}
