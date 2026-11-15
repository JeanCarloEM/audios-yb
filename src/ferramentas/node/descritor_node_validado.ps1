#requires -Version 7

. $PSScriptRoot\plano_release_node.ps1

function Copy-ValidatedNodeReleaseDescriptor {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [ValidateNotNull()]
        $Descriptor,

        [Parameter(Mandatory=$true)]
        [ValidateNotNull()]
        $Architecture
    )

    # Validar Architecture
    if ($Architecture -isnot [string] -or $Architecture -cnotin @('X64','X86','Arm64')) {
        throw [System.ArgumentException]::new("Architecture inválido.")
    }

    # Validar Descriptor: hashtable exatamente 6 chaves, grafia Ordinal
    if ($Descriptor -isnot [hashtable]) {
        throw [System.ArgumentException]::new("Descriptor deve ser hashtable.")
    }
    $expectedKeys = @('contract_version', 'manifest', 'release_plan', 'metadata_url', 'metadata_sha256', 'manifest_sha256')
    if ($Descriptor.Count -ne $expectedKeys.Count) {
        throw [System.ArgumentException]::new("Descriptor deve ter exatamente 6 chaves.")
    }
    foreach ($key in $expectedKeys) {
        if (-not $Descriptor.ContainsKey($key)) {
            throw [System.ArgumentException]::new("Descriptor deve conter chave '$key'.")
        }
    }
    foreach ($key in $Descriptor.Keys) {
        if ($key -isnot [string] -or $expectedKeys -cnotcontains $key) {
            throw [System.ArgumentException]::new("Descriptor não deve conter chave '$key'.")
        }
    }

    # contract_version: int1
    if ($Descriptor.contract_version -isnot [int] -or $Descriptor.contract_version -lt 1 -or $Descriptor.contract_version -gt 1) {
        throw [System.ArgumentException]::new("contract_version deve ser int1.")
    }

    # manifest: string
    if ($Descriptor.manifest -isnot [string]) {
        throw [System.ArgumentException]::new("manifest deve ser string.")
    }

    # release_plan: hashtable
    if ($Descriptor.release_plan -isnot [hashtable]) {
        throw [System.ArgumentException]::new("release_plan deve ser hashtable.")
    }

    # metadata_url: string exata https://nodejs.org/dist/index.json
    $expectedMetadataUrl = 'https://nodejs.org/dist/index.json'
    if ($Descriptor.metadata_url -isnot [string] -or $Descriptor.metadata_url -cne $expectedMetadataUrl) {
        throw [System.ArgumentException]::new("metadata_url deve ser '$expectedMetadataUrl'.")
    }

    # metadata_sha256: string lower64hex (não validado aqui, apenas formato)
    if ($Descriptor.metadata_sha256 -isnot [string] -or $Descriptor.metadata_sha256.Length -ne 64 -or $Descriptor.metadata_sha256 -cnotmatch '^[0-9a-f]{64}$') {
        throw [System.ArgumentException]::new("metadata_sha256 deve ser string de 64 caracteres hexadecimais minúsculos.")
    }

    # manifest_sha256: string lower64hex
    if ($Descriptor.manifest_sha256 -isnot [string] -or $Descriptor.manifest_sha256.Length -ne 64 -or $Descriptor.manifest_sha256 -cnotmatch '^[0-9a-f]{64}$') {
        throw [System.ArgumentException]::new("manifest_sha256 deve ser string de 64 caracteres hexadecimais minúsculos.")
    }

    # Validar release_plan: hashtable exatamente 9 chaves, grafia Ordinal
    $expectedPlanKeys = @('tool', 'platform', 'architecture', 'release_tag', 'asset_name', 'target_name', 'url', 'manifest_url', 'sha256')
    if ($Descriptor.release_plan.Count -ne $expectedPlanKeys.Count) {
        throw [System.ArgumentException]::new("release_plan deve ter exatamente 9 chaves.")
    }
    foreach ($key in $expectedPlanKeys) {
        if (-not $Descriptor.release_plan.ContainsKey($key)) {
            throw [System.ArgumentException]::new("release_plan deve conter chave '$key'.")
        }
    }
    foreach ($key in $Descriptor.release_plan.Keys) {
        if ($key -isnot [string] -or $expectedPlanKeys -cnotcontains $key) {
            throw [System.ArgumentException]::new("release_plan não deve conter chave '$key'.")
        }
    }

    # Validar valores de release_plan: strings Ordinal
    foreach ($key in $expectedPlanKeys) {
        if ($Descriptor.release_plan.$key -isnot [string]) {
            throw [System.ArgumentException]::new("release_plan.$key deve ser string.")
        }
    }

    # Validar release_tag: regex \Av(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\z
    $tagRegex = '\Av(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\z'
    if ($Descriptor.release_plan.release_tag -cnotmatch $tagRegex) {
        throw [System.ArgumentException]::new("release_plan.release_tag inválida.")
    }

    # Validar major >= 22
    $versionParts = $Descriptor.release_plan.release_tag -replace '^v', '' -split '\.'
    $major = [int]$versionParts[0]
    if ($major -lt 22) {
        throw [System.ArgumentException]::new("Major deve ser >= 22.")
    }

    # Validar platform: 'Windows'
    if ($Descriptor.release_plan.platform -cne 'Windows') {
        throw [System.ArgumentException]::new("release_plan.platform deve ser 'Windows'.")
    }

    # Validar tool: 'node'
    if ($Descriptor.release_plan.tool -cne 'node') {
        throw [System.ArgumentException]::new("release_plan.tool deve ser 'node'.")
    }

    # URLs e arquitetura sao conferidas pelo plano regenerado abaixo.

    # Validar manifest_sha256: SHA256 dos bytes UTF8 de manifest
    $sha256 = [System.Security.Cryptography.SHA256]::Create()
    try {
        $manifestBytes = [System.Text.UTF8Encoding]::new($false,$true).GetBytes($Descriptor.manifest)
        $hashBytes = $sha256.ComputeHash($manifestBytes)
        $computedHash = [System.BitConverter]::ToString($hashBytes) -replace '-', '' | ForEach-Object { $_.ToLowerInvariant() }
    } finally {
        $sha256.Dispose()
    }
    if ($computedHash -cne $Descriptor.manifest_sha256) {
        throw [System.ArgumentException]::new("manifest_sha256 diverge do hash do manifest.")
    }

    # Regenerar plano via New-NodeReleasePlan
    $regeneratedPlan = New-NodeReleasePlan -Tag $Descriptor.release_plan.release_tag -Manifest $Descriptor.manifest -Architecture $Architecture

    # Comparar plano regenerado com plano de entrada: mesmas 9 chaves, mesmas strings Ordinal
    foreach ($key in $expectedPlanKeys) {
        if ($regeneratedPlan.$key -cne $Descriptor.release_plan.$key) {
            throw [System.ArgumentException]::new("release_plan.$key diverge após regeneração.")
        }
    }

    # Retornar nova hashtable com 6 chaves: escalares + plano regenerado
    return @{
        contract_version = $Descriptor.contract_version
        manifest = $Descriptor.manifest
        release_plan = $regeneratedPlan
        metadata_url = $Descriptor.metadata_url
        metadata_sha256 = $Descriptor.metadata_sha256
        manifest_sha256 = $Descriptor.manifest_sha256
    }
}
