#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Position = 0)][string]$Csv,
    [string]$AprovacoesCsv,
    [string]$EvidenciasJson,
    [string]$CookiesArquivo,
    [string]$CookiesNavegador,
    [switch]$Interativo,
    [switch]$NaoInterativo,
    [switch]$SomenteAuditarExistentes,
    [switch]$ReavaliarPendentes,
    [ValidateRange(3, 12)][int]$ResultadosPorBusca = 7,
    [ValidateRange(1, 4)][int]$MaxTentativas = 2,
    [string]$Destino,
    [AllowNull()][AllowEmptyString()][string]$Marcador = '',
    [ValidateSet('Legado', 'Musical')][string]$ModeloNome = 'Legado',
    [Nullable[int]]$LarguraTrack = $null,
    [string]$ColunaAutor,
    [string]$ColunaTrack,
    [string]$ColunaTitulo,
    [switch]$Metatags,
    [string]$ColunaArtistaTag = 'Artista',
    [string]$ColunaTituloTag = 'Musica',
    [string]$ColunaAlbumTag,
    [string]$ColunaTrackTag,
    [string]$ColunaAutorTag,
    [string]$PreferenciaVocal = 'indiferentes'
)
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
[ordered]@{
    Csv=$Csv;Destino=$Destino;NaoInterativo=$NaoInterativo.IsPresent
    LarguraTrack=$LarguraTrack;MaxTentativas=$MaxTentativas
    MaxTentativasType=$MaxTentativas.GetType().FullName;Metatags=$Metatags.IsPresent
    ErrorAction=[string]$PSBoundParameters['ErrorAction']
} | ConvertTo-Json -Compress
