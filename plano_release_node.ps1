#requires -Version 7

function New-NodeReleasePlan {
    [CmdletBinding()]
    param(
        [Parameter()]
        [AllowNull()]
        $Tag,

        [Parameter()]
        [AllowNull()]
        $Manifest,

        [Parameter()]
        [AllowNull()]
        $Architecture
    )

    # Validar Tag é string
    if ($Tag -isnot [string]) { throw [System.ArgumentException]::new("Tag deve ser string.") }
    if ($Tag.Length -eq 0) { throw [System.ArgumentException]::new("Tag não pode ser vazia.") }
    # Regex para tag: \Av(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\z
    $tagRegex = '\Av(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\z'
    if ($Tag -cnotmatch $tagRegex) { throw [System.ArgumentException]::new("Tag inválida.") }

    # Validar major >= 22
    $versionParts = $Tag -replace '^v', '' -split '\.'
    $major = [int]$versionParts[0]
    if ($major -lt 22) { throw [System.ArgumentException]::new("Major deve ser >= 22.") }

    # Normalizar Architecture (apenas para montar asset)
    $archMap = @{
        'X64' = 'x64'
        'X86' = 'x86'
        'Arm64' = 'arm64'
    }
    if ($Architecture -isnot [string] -or $Architecture -cnotin @('X64','X86','Arm64')) { throw [System.ArgumentException]::new("Architecture inválido.") }
    $normalizedArch = $archMap[$Architecture]

    if ($Manifest -isnot [string] -or $Manifest.Length -eq 0 -or $Manifest.Length -gt 1048576) { throw [System.ArgumentException]::new('Manifest deve ser string de 1..1048576 caracteres.') }
    # Processar manifest: split CRLF/LF, ignorar vazias
    $lines = $Manifest -split '\r?\n'
    $validLines = $lines | Where-Object { $_ -ne '' }

    # Regex para linha GNU: \A([0-9a-fA-F]{64}) [ *]([A-Za-z0-9][A-Za-z0-9._-]{0,254}(?:/[A-Za-z0-9][A-Za-z0-9._-]{0,254})*)\z
    $gnuLineRegex = '\A([0-9a-fA-F]{64}) [ *]([A-Za-z0-9][A-Za-z0-9._-]{0,254}(?:/[A-Za-z0-9][A-Za-z0-9._-]{0,254})*)\z'
    $targetAsset = "win-$normalizedArch/node.exe"
    $count = 0
    $sha256 = ''

    foreach ($line in $validLines) {
        if ($line -notmatch $gnuLineRegex) { throw [System.ArgumentException]::new("Linha malformada no manifest: $line") }
        $hash = $matches[1].ToLowerInvariant()
        $assetName = $matches[2]

        # A regex GNU ja restringe os segmentos; contar somente o asset literal.
        if ([string]::Equals($assetName, $targetAsset, [StringComparison]::Ordinal)) {
            $count++
            $sha256 = $hash
        }
    }

    if ($count -ne 1) {
        throw [System.ArgumentException]::new("Asset $targetAsset deve aparecer exatamente uma vez no manifest.")
    }

    return @{
        tool = 'node'
        platform = 'Windows'
        architecture = $Architecture
        release_tag = $Tag
        asset_name = $targetAsset
        target_name = 'node.exe'
        url = "https://nodejs.org/dist/$Tag/$targetAsset"
        manifest_url = "https://nodejs.org/dist/$Tag/SHASUMS256.txt"
        sha256 = $sha256
    }
}
