#requires -Version 7
function Select-NodeLtsRelease {
    [CmdletBinding()]
    param(
        [AllowNull()][object]$Metadata,
        [AllowNull()][object]$Architecture
    )

    # Validação de Metadata
    if ($null -eq $Metadata) { throw "Metadata é obrigatório" }
    if ($Metadata -isnot [string]) { throw "Metadata deve ser string" }
    if ($Metadata.Length -lt 1 -or $Metadata.Length -gt 2097152) { throw "Metadata deve ter entre 1 e 2097152 caracteres" }

    # Validação de Architecture
    if ($null -eq $Architecture) { throw "Architecture é obrigatório" }
    if ($Architecture -isnot [string]) { throw "Architecture deve ser string" }
    if ($Architecture -cnotin 'X64', 'X86', 'Arm64') { throw "Architecture deve ser X64, X86 ou Arm64" }

    # Mapeamento de arquitetura para nome de arquivo
    $archMap = @{
        'X64'  = 'win-x64-exe'
        'X86'  = 'win-x86-exe'
        'Arm64' = 'win-arm64-exe'
    }
    $targetFile = $archMap[$Architecture]

    # Parse JSON com JsonDocument
    $doc = $null
    try {
        $doc = [System.Text.Json.JsonDocument]::Parse($Metadata, [System.Text.Json.JsonDocumentOptions]@{ MaxDepth = 16 })
        $root = $doc.RootElement

        # Raiz deve ser array
        if (-not ($root.ValueKind -eq 'Array')) { throw "Raiz JSON deve ser array" }
        $count = $root.GetArrayLength()
        if ($count -lt 1 -or $count -gt 4096) { throw "Array deve ter entre 1 e 4096 itens" }

        # Coleção de versões válidas e candidatos
        $seenVersions = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::Ordinal)
        $candidates = @()

        for ($i = 0; $i -lt $count; $i++) {
            $item = $root[$i]
            if ($item.ValueKind -ne 'Object') { throw "Item não é objeto" } # Deve ser objeto

            # Extrair campos com EnumerateObject para detectar duplicatas
            $version = $null
            $lts = $null
            $files = $null
            $seenFields = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::Ordinal)

            $isCandidate = $true
            foreach ($prop in $item.EnumerateObject()) {
                $canonical = @(@('version','lts','files') | Where-Object { [string]::Equals($_,$prop.Name,[StringComparison]::OrdinalIgnoreCase) })
                if ($canonical.Count -eq 0) { continue }
                if ($prop.Name -cne $canonical[0]) { throw "Alias de campo critico: $($prop.Name)" }
                $added = $seenFields.Add($prop.Name)
                if (-not $added) { throw "Campo duplicado: $($prop.Name)" }

                switch -CaseSensitive ($prop.Name) {
                    'version' {
                        if ($prop.Value.ValueKind -ne 'String') { throw "Campo 'version' deve ser string" }
                        $version = $prop.Value.GetString()
                    }
                    'lts' {
                        if ($prop.Value.ValueKind -eq 'False') {
                            $isCandidate = $false
                        } elseif ($prop.Value.ValueKind -eq 'String') {
                            $ltsValue = $prop.Value.GetString()
                            if ([string]::IsNullOrWhiteSpace($ltsValue)) { throw "Campo 'lts' é string vazia" }
                            $lts = $ltsValue
                        } else {
                            throw "Campo 'lts' deve ser string ou false"
                        }
                    }
                    'files' {
                        if ($prop.Value.ValueKind -eq 'Array') {
                            $files = @()
                            foreach ($f in $prop.Value.EnumerateArray()) {
                                if ($f.ValueKind -ne 'String') { throw "Item de 'files' deve ser string" }
                                $str = $f.GetString()
                                if ([string]::IsNullOrWhiteSpace($str)) { throw "Item de 'files' não pode ser vazio" }
                                $files += $str
                            }
                        } else {
                            throw "Campo 'files' deve ser array"
                        }
                    }
                    default {
                        # Ignora campos desconhecidos
                    }
                }
            }

            # Exigir 3 campos críticos vistos
            if ($seenFields.Count -ne 3) { throw "Deve haver exatamente 3 campos críticos: version, lts, files" }

            # Validar version

            # Validar duplicatas de version
            $added = $seenVersions.Add($version)
            if (-not $added) { throw "Versão duplicada: $version" }
            if (-not $isCandidate) { continue }
            if ($version -cnotmatch '\Av(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\z') { continue }

            # Validar lts: deve ser string não vazia
            if ([string]::IsNullOrWhiteSpace($lts)) { throw "Campo 'lts' é vazio" }

            # Validar files: deve conter targetFile
            if ($null -eq $files -or $files.Count -eq 0) { continue }
            if (-not ($files -ccontains $targetFile)) { continue }

            # Extrair versão numérica para comparação
            $parts = $version -replace '^v', '' -split '\.'
            $major = [int]$parts[0]
            $minor = [int]$parts[1]
            $patch = [int]$parts[2]

            # Major >= 22
            if ($major -lt 22) { continue }

            # Registrar candidato
            $candidates += [pscustomobject]@{
                Version = $version
                Major   = $major
                Minor   = $minor
                Patch   = $patch
            }
        }

        # Escolher maior versão
        if ($candidates.Count -eq 0) {
            throw "Nenhum candidato LTS válido encontrado"
        }

        $best = $candidates | Sort-Object -Property Major, Minor, Patch -Descending | Select-Object -First 1

        return $best.Version
    } catch {
        throw
    } finally {
        if ($null -ne $doc) { $doc.Dispose() }
    }
}
