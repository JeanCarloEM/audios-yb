#requires -Version 7.0
. (Join-Path $PSScriptRoot 'copia_stream_node.ps1')
function Receive-NodeBinaryStream {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][uri]$Uri,
        [AllowNull()][IO.Stream]$Destination,
        [AllowNull()][object]$MaxBytes = [long]134217728,
        [AllowNull()][object]$ExpectedSha256,
        [ValidateRange(1,300)][int]$TimeoutSeconds = 120,
        [System.Net.Http.HttpMessageHandler]$Handler = $null,
        [Threading.CancellationToken]$CancellationToken = [Threading.CancellationToken]::None
    )

    $cts = $null
    $client = $null
    $request = $null
    $response = $null
    $stream = $null


    try {
        $match = [regex]::Match($Uri.AbsoluteUri, '\Ahttps://nodejs\.org/dist/v(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})/win-(x64|x86|arm64)/node\.exe\z')
        if (-not $match.Success -or [int]$match.Groups[1].Value -lt 22) { throw [ArgumentException]::new('URI Node de binario nao autorizada') }
        if ($null -eq $Destination -or -not $Destination.CanWrite) { throw [ArgumentException]::new('Destination deve ser stream gravavel') }
        if ($MaxBytes -isnot [long] -or $MaxBytes -lt 1 -or $MaxBytes -gt 536870912) { throw [ArgumentException]::new('MaxBytes long fora de 1..536870912') }
        if ($ExpectedSha256 -isnot [string] -or $ExpectedSha256 -cnotmatch '\A[0-9a-f]{64}\z') { throw [ArgumentException]::new('SHA256 lowercase obrigatorio') }

        # Criar cliente e handler
        $ownHandler = $null
        try {
            if ($Handler) {
                $ownHandler = $Handler
                if ($Handler -is [System.Net.Http.HttpClientHandler]) {
                    $Handler.AllowAutoRedirect = $false
                    $Handler.UseCookies = $false
                    $Handler.UseDefaultCredentials = $false
                }
            } else {
                $ownHandler = New-Object System.Net.Http.HttpClientHandler
                $ownHandler.AllowAutoRedirect = $false
                $ownHandler.UseCookies = $false
                $ownHandler.UseDefaultCredentials = $false
            }

            $client = [System.Net.Http.HttpClient]::new($ownHandler,($null -eq $Handler))
            $client.Timeout = [System.Threading.Timeout]::InfiniteTimeSpan

            $cts = [Threading.CancellationTokenSource]::CreateLinkedTokenSource($CancellationToken,[Threading.CancellationToken]::None)
            $cts.CancelAfter([System.TimeSpan]::FromSeconds($TimeoutSeconds))

            $request = New-Object System.Net.Http.HttpRequestMessage([System.Net.Http.HttpMethod]::Get, $Uri)
            $request.Headers.UserAgent.ParseAdd('node-binary-downloader/1.0')

            $cts.Token.ThrowIfCancellationRequested()
            $response = $client.SendAsync($request, [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead, $cts.Token).GetAwaiter().GetResult()



            if ($response.StatusCode -ne [System.Net.HttpStatusCode]::OK) { throw 'Status diferente de 200' }
            $contentLength = $response.Content.Headers.ContentLength
            if ($null -ne $contentLength -and ($contentLength -lt 1 -or $contentLength -gt $MaxBytes)) { throw 'Content-Length fora do limite' }
            $stream = $response.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
            $receipt = Copy-CheckedNodeBinaryStream -Source $stream -Destination $Destination -MaxBytes $MaxBytes -ExpectedSha256 $ExpectedSha256 -TimeoutSeconds $TimeoutSeconds -CancellationToken $cts.Token
            if ($null -ne $contentLength -and $receipt.size -ne $contentLength) { throw 'Content-Length diverge dos bytes recebidos' }
            return $receipt
        } finally {
            # Liberar recursos
            if ($null -ne $response) { $response.Dispose() }
            if ($null -ne $request) { $request.Dispose() }
            if ($null -ne $stream) { $stream.Dispose() }

            if ($null -ne $cts) { $cts.Cancel() }
            if ($null -ne $cts) { $cts.Dispose() }
            if ($null -eq $client -and $null -ne $ownHandler -and $null -eq $Handler) {
                $ownHandler.Dispose()
            }
        }
    } finally {
        if ($null -ne $client) { $client.Dispose() }
    }
}
