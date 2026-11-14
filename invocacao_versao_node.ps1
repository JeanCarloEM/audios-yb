#requires -Version 7.0
function Invoke-NodeVersionProcess {
    [CmdletBinding()]
    param([AllowNull()][object]$Executable)
    if ($Executable -isnot [string] -or [string]::IsNullOrWhiteSpace($Executable) -or -not [IO.Path]::IsPathFullyQualified($Executable)) { throw [ArgumentException]::new('Executable deve ser caminho absoluto literal') }
    $item = Get-Item -LiteralPath $Executable -Force -ErrorAction Stop
    if ($item -isnot [IO.FileInfo] -or -not $item.Exists) { throw [ArgumentException]::new('Executable deve ser arquivo existente') }
    $Executable = $item.FullName
    [string[]]$Arguments = @('--version')
    [int]$TimeoutSeconds = 15
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $Executable
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [Text.Encoding]::UTF8
    $psi.WorkingDirectory = [IO.Path]::GetDirectoryName($Executable)
    [string[]]$nodeEnvironmentKeys = $psi.Environment.Keys
    foreach ($name in $nodeEnvironmentKeys) {
        if ($name.StartsWith('NODE_',[StringComparison]::OrdinalIgnoreCase)) { [void]$psi.Environment.Remove($name) }
    }
    foreach ($argument in $Arguments) { $psi.ArgumentList.Add([string]$argument) }
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $p = New-Object System.Diagnostics.Process
    $p.StartInfo = $psi
    try {
        [void]$p.Start()
        $outTask = $p.StandardOutput.ReadToEndAsync()
        $errTask = $p.StandardError.ReadToEndAsync()
        if (-not $p.WaitForExit([Math]::Max(0, $TimeoutSeconds * 1000 - [int]$watch.ElapsedMilliseconds))) {
            try { $p.Kill() } catch {}
            try { $p.WaitForExit(5000) | Out-Null } catch {}
            return @{ code = -1; out = ''; err = 'TIMEOUT: processo excedeu o limite'; timeout = $true }
        }
        $drainMillis = [Math]::Max(0, $TimeoutSeconds * 1000 - [int]$watch.ElapsedMilliseconds)
        if (-not [Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]@($outTask,$errTask), $drainMillis)) {
            return @{ code = -1; out = ''; err = 'TIMEOUT: captura de saida excedeu o limite'; timeout = $true }
        }
        return @{ code = $p.ExitCode; out = $outTask.GetAwaiter().GetResult(); err = $errTask.GetAwaiter().GetResult(); timeout = $false }
    }
    finally { $p.Dispose() }
}
