#requires -Version 7.0
. (Join-Path $PSScriptRoot 'transporte_documentos_node.ps1')
. (Join-Path $PSScriptRoot 'selecao_release_node.ps1')
. (Join-Path $PSScriptRoot 'plano_release_node.ps1')

function Get-NodeReleaseDescriptor {
    [CmdletBinding()]
    param(
        [AllowNull()][object]$Architecture,
        [System.Net.Http.HttpMessageHandler]$Handler = $null,
        [ValidateRange(1,120)][int]$TimeoutSeconds = 30
    )

    # Validar arquitetura ANTES de qualquer rede
    $validArchs = @('X64','X86','Arm64')
    if ($Architecture -isnot [string] -or $Architecture -cnotin $validArchs) {
        throw [ArgumentException]::new('Arquitetura inválida. Deve ser X64, X86 ou Arm64.')
    }

    $metadataUrl = 'https://nodejs.org/dist/index.json'
    $metadataBytes = Get-NodeReleaseDocumentBytes -Uri $metadataUrl -MaxBytes 2097152 -Handler $Handler -TimeoutSeconds $TimeoutSeconds
    $metadataText = [Text.UTF8Encoding]::new($false,$true).GetString($metadataBytes)
    $tag = Select-NodeLtsRelease -Metadata $metadataText -Architecture $Architecture
    $manifestUrl = 'https://nodejs.org/dist/'+$tag+'/SHASUMS256.txt'
    $manifestBytes = Get-NodeReleaseDocumentBytes -Uri $manifestUrl -MaxBytes 1048576 -Handler $Handler -TimeoutSeconds $TimeoutSeconds
    $manifestText = [Text.UTF8Encoding]::new($false,$true).GetString($manifestBytes)
    $plan = New-NodeReleasePlan -Tag $tag -Manifest $manifestText -Architecture $Architecture

        # Calcular hashes dos bytes originais
        $shaMeta = [System.Security.Cryptography.SHA256]::Create()
        try {
            $metaHashBytes = $shaMeta.ComputeHash($metadataBytes)
            $metaHashStr = [System.BitConverter]::ToString($metaHashBytes).Replace('-', '').ToLowerInvariant()
        } finally {
            $shaMeta.Dispose()
        }

        $shaManifest = [System.Security.Cryptography.SHA256]::Create()
        try {
            $manifestHashBytes = $shaManifest.ComputeHash($manifestBytes)
            $manifestHashStr = [System.BitConverter]::ToString($manifestHashBytes).Replace('-', '').ToLowerInvariant()
        } finally {
            $shaManifest.Dispose()
        }

        return @{
            contract_version = [int]1
            manifest = $manifestText
            release_plan = $plan
            metadata_url = $metadataUrl
            metadata_sha256 = $metaHashStr
            manifest_sha256 = $manifestHashStr
        }
}
