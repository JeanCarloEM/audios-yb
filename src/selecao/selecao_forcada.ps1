# forced-selection-correction-v1
# Selecao forcada por metadados nao confirma musica, versao ou ausencia de vocais.
function Select-ForcedAudioCandidate {
    [CmdletBinding()]
    param(

        [AllowNull()][AllowEmptyCollection()][object]$Items,

        [AllowNull()][AllowEmptyString()][string]$Artist,

        [AllowNull()][AllowEmptyString()][string]$Song
    )

    # Usa Normal do chamador, sem duplicar normalizacao.


    # Normalizar inputs
    $artistNorm = Normal $Artist
    $songNorm = Normal $Song

    # Se artist ou song normalizados forem vazios, retornar null
    if ([string]::IsNullOrWhiteSpace($artistNorm) -or [string]::IsNullOrWhiteSpace($songNorm)) {
        return $null
    }

    # Se Items for nulo ou vazio, retornar null
    if ($null -eq $Items -or $Items.Count -eq 0) {
        return $null
    }

    # Iterar sobre Items na ordem recebida
    foreach ($item in $Items) {
        # Ignorar entrada malformada: não é IDictionary
        if ($item -isnot [System.Collections.IDictionary]) {
            continue
        }

        # Verificar chaves obrigatórias: id, titulo, canal
        $hasId = $item.Contains('id')
        $hasTitulo = $item.Contains('titulo')
        $hasCanal = $item.Contains('canal')

        if (-not $hasId -or -not $hasTitulo -or -not $hasCanal) {
            continue
        }

        # Verificar tipos: id, titulo, canal devem ser string (sem coerção de números/bools)
        $idVal = $item['id']
        $tituloVal = $item['titulo']
        $canalVal = $item['canal']

        if ($idVal -isnot [string] -or $tituloVal -isnot [string] -or $canalVal -isnot [string]) {
            continue
        }

        # ID deve ter exatamente 11 caracteres ASCII [A-Za-z0-9_-] com ancoras estritas
        if ($idVal.Length -ne 11 -or $idVal -notmatch '^[A-Za-z0-9_-]{11}$') {
            continue
        }

        # Titulo e canal não podem ser brancos
        if ([string]::IsNullOrWhiteSpace($tituloVal) -or [string]::IsNullOrWhiteSpace($canalVal)) {
            continue
        }

        # Construir quadro: ' '+Normal(titulo+' '+canal)+' '
        $quadro = ' ' + (Normal ($tituloVal + ' ' + $canalVal)) + ' '

        # Verificar se o quadro contém ' '+Normal(Artist)+' ' e ' '+Normal(Song)+' ' (ordinal)
        $padraoArtist = ' ' + $artistNorm + ' '
        $padraoSong = ' ' + $songNorm + ' '

        if ($quadro.Contains($padraoArtist) -and $quadro.Contains($padraoSong)) {
            # Retornar nova hashtable com id, titulo, canal como strings originais
            return @{
                id = $idVal
                titulo = $tituloVal
                canal = $canalVal
            }
        }
    }

    # Sem elegível, retornar null
    return $null
}
