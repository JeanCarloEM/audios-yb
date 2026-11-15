#requires -Version 7.0
. (Join-Path $PSScriptRoot '../release/aquisicao_documentos_ffmpeg.ps1')
. (Join-Path $PSScriptRoot '../transporte/download_temporario_ffmpeg.ps1')
. (Join-Path $PSScriptRoot 'instalacao_executavel_ffmpeg.ps1')
function Install-MissingFfmpegTools {
    [CmdletBinding()]
    param(
        [Parameter(Position=0)][AllowNull()][object]$RootDirectory,
        [Parameter(Position=1)][AllowNull()][object]$Architecture,
        [Parameter(Position=2)][AllowNull()][object]$Invoker,
        [Parameter(Position=3)]
        [ValidateRange(1,120)]
        [int]$DocumentTimeoutSeconds = 30,
        [Parameter(Position=4)]
        [ValidateRange(1,300)]
        [int]$TimeoutSeconds = 120,
        [Parameter(Position=5)]
        [System.Net.Http.HttpMessageHandler]$Handler = $null,
        [Parameter(Position=6)]
        [System.Threading.CancellationToken]$CancellationToken = [System.Threading.CancellationToken]::None,
        [Parameter(Position=7)][AllowNull()][object]$RequestedTools = @('ffmpeg','ffprobe')
    )
    if ($null -eq $RootDirectory) { throw "RootDirectory não pode ser nulo." }
    if ($RootDirectory -isnot [string]) { throw "RootDirectory deve ser uma string." }
    if ([string]::IsNullOrEmpty($RootDirectory)) { throw "RootDirectory não pode ser vazio." }
    if (-not [IO.Path]::IsPathFullyQualified($RootDirectory)) { throw "RootDirectory deve ser um caminho totalmente qualificado." }
    if ($null -eq $Architecture) { throw "Architecture não pode ser nulo." }
    if ($Architecture -isnot [string]) { throw "Architecture deve ser uma string." }
    if ($Architecture -cnotin @('X64','Arm64')) { throw "Architecture deve ser 'X64' ou 'Arm64' (case-sensitive)." }
    if ($null -eq $Invoker) { throw "Invoker não pode ser nulo." }
    if ($Invoker -isnot [scriptblock]) { throw "Invoker deve ser um scriptblock." }
    if ($RequestedTools -isnot [array] -or $RequestedTools.Count -lt 1 -or $RequestedTools.Count -gt 2) { throw 'RequestedTools deve ser array com1ou2 ferramentas.' }
    foreach ($ffmpegSuiteChoice in $RequestedTools) { if ($ffmpegSuiteChoice -isnot [string] -or $ffmpegSuiteChoice -cnotin @('ffmpeg','ffprobe')) { throw 'Ferramenta selecionada inválida.' } }
    if ($RequestedTools.Count -eq 2 -and $RequestedTools[0] -ceq $RequestedTools[1]) { throw 'Seleção duplicada.' }
    $ffmpegSuiteRequested = @(foreach ($ffmpegSuiteChoice in @('ffmpeg','ffprobe')) { if ($RequestedTools -ccontains $ffmpegSuiteChoice) { $ffmpegSuiteChoice } })
    $CancellationToken.ThrowIfCancellationRequested()
    $rootItem = Get-Item -LiteralPath $RootDirectory -ErrorAction Stop
    if ($rootItem -isnot [IO.DirectoryInfo]) { throw "RootDirectory deve ser diretório." }
    $rootPath = $rootItem.FullName
    $targets = @()
    $missing = @()
    foreach ($tool in $ffmpegSuiteRequested) {
        $path = Join-Path $rootPath ($tool + '.exe')
        if ([IO.Directory]::Exists($path)) {
            throw "O caminho especificado é um diretório, não um arquivo: $path"
        }
        if ([IO.File]::Exists($path)) {
            $targets += @{status='preserved'; tool=$tool; target_path=$path}
        } else {
            $missing += $tool
        }
    }
    $CancellationToken.ThrowIfCancellationRequested()
    if ($missing.Count -eq 0) {
        return @{root_path=$rootPath; targets=$targets}
    }
    $CancellationToken.ThrowIfCancellationRequested()
    $descriptor = Get-FfmpegReleaseDescriptor -Architecture $Architecture -TimeoutSeconds $DocumentTimeoutSeconds -Handler $Handler
    $CancellationToken.ThrowIfCancellationRequested()
    $plan = $descriptor.release_plan
    $expectedRoot = [IO.Path]::GetFileNameWithoutExtension($plan.asset_name)
    $ffmpegSuiteContext = @{
        Root = $rootPath
        Missing = @($missing)
        Requested = @($ffmpegSuiteRequested)
        Build = $plan.build_version
        ExpectedRoot = $expectedRoot
        Invoker = $Invoker
        Seconds = $TimeoutSeconds
        Token = $CancellationToken
        Receipts = @{}
    }
    foreach ($t in $targets) {
        if ($t.status -eq 'preserved') {
            $ffmpegSuiteContext.Receipts[$t.tool] = $t
        }
    }
    $receipt = Invoke-WithFfmpegDownloadedArchive -RootDirectory $rootPath -Uri $plan.url -ExpectedSize $descriptor.archive_size -ExpectedSha256 $plan.sha256 -TimeoutSeconds $TimeoutSeconds -Handler $Handler -CancellationToken $CancellationToken -Action {
        param($stream, $downloadReceipt)
        foreach ($ffmpegSuiteTool in $ffmpegSuiteContext.Missing) {
            $ffmpegSuiteContext.Token.ThrowIfCancellationRequested()
            $receipt = Install-FfmpegArchiveExecutable -RootDirectory $ffmpegSuiteContext.Root -ArchiveStream $stream -ExpectedRootDirectory $ffmpegSuiteContext.ExpectedRoot -Tool $ffmpegSuiteTool -ExpectedBuildVersion $ffmpegSuiteContext.Build -Invoker $ffmpegSuiteContext.Invoker -TimeoutSeconds $ffmpegSuiteContext.Seconds -CancellationToken $ffmpegSuiteContext.Token
            $ffmpegSuiteContext.Receipts[$ffmpegSuiteTool] = $receipt
        }
    }
    return @{
        root_path = $ffmpegSuiteContext.Root
        targets = @(foreach ($ffmpegSuiteChoice in $ffmpegSuiteContext.Requested) { $ffmpegSuiteContext.Receipts[$ffmpegSuiteChoice] })
    }
}
