#requires -Version 7.0
. (Join-Path $PSScriptRoot 'candidato_node.ps1')
. (Join-Path $PSScriptRoot 'verificacao_candidato_node.ps1')
. (Join-Path $PSScriptRoot 'aquisicao_descritor_node.ps1')
. (Join-Path $PSScriptRoot 'transporte_binario_node.ps1')
. (Join-Path $PSScriptRoot 'publicacao_artefato_node.ps1')
. (Join-Path $PSScriptRoot 'descritor_node_validado.ps1')

function Install-NodeDependency {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)][string]$Root,
        [AllowNull()][object]$Architecture = [Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString(),
        [AllowNull()][object]$Invoker,
        [System.Net.Http.HttpMessageHandler]$Handler = $null,
        [ValidateRange(1,120)][int]$TimeoutSecondsHTTP = 30,
        [ValidateRange(1,300)][int]$TimeoutSecondsBinary = 120,
        [AllowNull()][object]$Descriptor
    )

    if (-not $IsWindows) { throw [PlatformNotSupportedException]::new('Bootstrap Node disponivel somente para Windows nesta etapa.') }
    if ($Architecture -isnot [string] -or $Architecture -cnotin @('X64','X86','Arm64')) { throw [ArgumentException]::new('Arquitetura Windows invalida.') }
    if ($Invoker -isnot [scriptblock]) { throw [ArgumentException]::new('Invoker deve ser scriptblock.') }
    if ([string]::IsNullOrWhiteSpace($Root)) { throw 'Root não pode ser branco' }
    $directory = Get-Item -LiteralPath $Root -Force -ErrorAction Stop
    if (-not $directory.Exists -or $directory -isnot [System.IO.DirectoryInfo]) { throw 'Root deve ser diretório existente' }
    $Root = $directory.FullName

    $targetPath = Join-Path $Root 'node.exe'
    if ([System.IO.File]::Exists($targetPath) -or [System.IO.Directory]::Exists($targetPath)) {
        throw 'Destino preexistente preservado; bootstrap nao substitui arquivos existentes'
    }

    # Optional caller descriptor is snapshotted before candidate creation or HTTP.
    $descriptorSnapshot = $null
    if ($PSBoundParameters.ContainsKey('Descriptor')) {
        $descriptorSnapshot = Copy-ValidatedNodeReleaseDescriptor -Descriptor $Descriptor -Architecture $Architecture
    }

    # install-nested-lifetime-v1: verificar/publicar antes de sair da Action proprietaria.
    return Invoke-NodeCandidateFile -Root $Root -Action {
        param($candidatePath, $writer)
        $package = if ($null -ne $descriptorSnapshot) { $descriptorSnapshot } else { Get-NodeReleaseDescriptor -Architecture $Architecture -Handler $Handler -TimeoutSeconds $TimeoutSecondsHTTP }
        if ($package.contract_version -isnot [int] -or $package.contract_version -ne 1) { throw 'Contrato do descritor invalido' }
        $transfer = Receive-NodeBinaryStream -Uri $package.release_plan.url -Destination $writer -MaxBytes ([long]134217728) -ExpectedSha256 $package.release_plan.sha256 -Handler $Handler -TimeoutSeconds $TimeoutSecondsBinary
        $writer.Flush($true)
        $writer.Dispose()

        return Invoke-WithVerifiedNodeCandidate -Path $candidatePath -ExpectedSize $transfer.size -Invoker $Invoker -ExpectedSha256 $package.release_plan.sha256 -ExpectedVersion $package.release_plan.release_tag -Action {
            param($metadata, $verifiedPath, $readStream)
            $publication = Publish-NodeReleaseArtifact -Root $Root -SourcePath $verifiedPath -Tag $package.release_plan.release_tag -Manifest $package.manifest -Architecture $Architecture

            return @{
                contract_version = [int]1
                publication = $publication
                version = $metadata.version
                metadata_url = $package.metadata_url
                metadata_sha256 = $package.metadata_sha256
                manifest_sha256 = $package.manifest_sha256
            }
        }
    }
}
