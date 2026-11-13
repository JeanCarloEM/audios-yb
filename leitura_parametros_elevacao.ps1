#requires -Version 7.0
. (Join-Path $PSScriptRoot 'parametros_elevacao.ps1')
function ConvertFrom-ElevationParameterPayload {
    [CmdletBinding()]
    param(
        [AllowNull()][object]$Payload
    )

    # Exigir string não vazia, <=1398104 chars, alfabeto Base64 sem whitespace
    if ($null -eq $Payload) {
        throw "Payload não pode ser nulo."
    }
    if ($Payload -isnot [string]) {
        throw "Payload deve ser string."
    }
    if ($Payload.Length -eq 0) {
        throw "Payload não pode ser string vazia."
    }
    if ($Payload.Length -gt 1398104) {
        throw "Payload excede 1398104 caracteres."
    }
    if ($Payload -match '\s') {
        throw "Payload não pode conter whitespace."
    }
    if ($Payload -cnotmatch '\A[A-Za-z0-9+/]*={0,2}\z') {
        throw "Payload deve conter apenas caracteres Base64 válidos."
    }

    # FromBase64String, bytes <= 1 MiB
    try {
        $bytes = [Convert]::FromBase64String($Payload)
    } catch {
        throw "Payload Base64 inválido."
    }
    if ($bytes.Length -gt 1048576) {
        throw "Payload serializado excede 1 MiB."
    }

    # UTF8 estrito (new UTF8Encoding(false,true))
    try {
        $utf8 = New-Object System.Text.UTF8Encoding($false, $true)
        $xmlString = $utf8.GetString($bytes)
    } catch {
        throw "Decodificação UTF8 falhou."
    }

    # Pré-validar XML via XmlReaderSettings
    $settings = New-Object System.Xml.XmlReaderSettings
    $settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
    $settings.XmlResolver = $null
    $settings.MaxCharactersInDocument = 1048576

    $reader = $null
    $stringReader = $null
    try {
        $stringReader = New-Object System.IO.StringReader($xmlString)
        $reader = [System.Xml.XmlReader]::Create($stringReader, $settings)
        while ($reader.Read()) {
            if ($reader.Depth -gt 16) {
                throw "Profundidade XML excede 16."
            }
        }
    } catch {
        throw "XML malformado ou violação de restrição."
    } finally {
        if ($null -ne $reader) {
            $reader.Dispose()
        }
        if ($null -ne $stringReader) {
            $stringReader.Dispose()
        }
    }

    # Só então PSSerializer.Deserialize
    try {
        $deserialized = [Management.Automation.PSSerializer]::Deserialize($xmlString)
    } catch {
        throw "Deserialização PSSerializer falhou."
    }

    # Exigir tipo exato Hashtable, 2 chaves exatas case-sensitive version/parameters
    if ($null -eq $deserialized -or $deserialized.GetType() -ne [System.Collections.Hashtable]) {
        throw "Payload deve deserializar para Hashtable."
    }
    if ($deserialized.Count -ne 2) {
        throw "Payload deve conter exatamente 2 chaves."
    }
    if (-not ($deserialized.Keys -ccontains 'version') -or -not ($deserialized.Keys -ccontains 'parameters')) {
        throw "Payload deve conter chaves 'version' e 'parameters'."
    }
    if ($deserialized.Count -gt 2) {
        throw "Payload não pode conter chaves extras."
    }

    # version.GetType() == Int32 e valor 1
    $version = $deserialized['version']
    if ($null -eq $version -or $version.GetType() -ne [int]) {
        throw "Chave 'version' deve ser Int32."
    }
    if ($version -ne 1) {
        throw "Chave 'version' deve ser igual a 1."
    }

    # parameters tipo exato Hashtable
    $parameters = $deserialized['parameters']
    if ($null -eq $parameters -or $parameters.GetType() -ne [System.Collections.Hashtable]) {
        throw "Chave 'parameters' deve ser Hashtable."
    }

    # Reusar ConvertTo-ElevationParameterPayload para validar chaves/limites/tipos/duplicatas do mapa
    # descartar payload gerado; retornar novo Hashtable copiado, sem envelope
    try {
        $null = ConvertTo-ElevationParameterPayload -BoundParameters $parameters
    } catch {
        throw "Validação de parâmetros falhou."
    }

    # Retornar novo Hashtable copiado, sem envelope
    $result = @{}
    foreach ($key in $parameters.Keys) {
        $result[$key] = $parameters[$key]
    }
    return $result
}
