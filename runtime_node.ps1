#requires -Version 7
. (Join-Path $PSScriptRoot 'cache_node.ps1')
. (Join-Path $PSScriptRoot 'invocacao_versao_node.ps1')
. (Join-Path $PSScriptRoot 'versao_arquivo_node.ps1')

function Get-NodeCandidateVersionInfo([string]$Path) {
    # Reads PE resources; does not load or execute the candidate.
    return [Diagnostics.FileVersionInfo]::GetVersionInfo($Path)
}

function Find-VerifiedExistingNodeRuntime {
    [CmdletBinding()]
    param([string]$Path, [scriptblock]$Invoker, [Net.Http.HttpMessageHandler]$Handler=$null,
          [hashtable]$ManifestCache=@{})
    if ([string]::IsNullOrWhiteSpace($Path) -or -not [IO.Path]::IsPathFullyQualified($Path)) { return $null }
    try { $item=Get-Item -LiteralPath $Path -Force -ErrorAction Stop }
    catch [Management.Automation.ItemNotFoundException] { return $null }
    if ($item -isnot [IO.FileInfo] -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $null }
    $stream=[IO.File]::Open($item.FullName,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
    try {
        if ($stream.Length -lt 1 -or $stream.Length -gt 134217728) { return $null }
        $tag=Get-NodeFileVersionHint -VersionInfo (Get-NodeCandidateVersionInfo -Path $item.FullName)
        if ($null -eq $tag) { return $null }
        $sha=[Security.Cryptography.SHA256]::Create()
        try { $actualHash=[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','').ToLowerInvariant() }
        finally { $sha.Dispose() }
        if (-not $ManifestCache.ContainsKey($tag)) {
            $bytes=Get-NodeReleaseDocumentBytes -Uri ('https://nodejs.org/dist/'+$tag+'/SHASUMS256.txt') -Handler $Handler
            $ManifestCache[$tag]=[Text.UTF8Encoding]::new($false,$true).GetString($bytes)
        }
        $manifest=$ManifestCache[$tag]
        $assets=@(foreach($line in ($manifest -split '\r?\n')) {
            $m=[regex]::Match($line,'\A(?<sha>[0-9a-fA-F]{64}) [ *]win-(?<arch>x64|x86|arm64)/node\.exe\z')
            if ($m.Success -and $m.Groups['sha'].Value.ToLowerInvariant() -ceq $actualHash) { $m.Groups['arch'].Value }
        })
        if ($assets.Count -ne 1) { return $null }
        $architecture=@{x64='X64';x86='X86';arm64='Arm64'}[$assets[0]]
        $plan=New-NodeReleasePlan -Tag $tag -Manifest $manifest -Architecture $architecture
        return Invoke-WithVerifiedNodeCandidate -Path $item.FullName -ExpectedSize $stream.Length -ExpectedSha256 $plan.sha256 -ExpectedVersion $tag -Invoker $Invoker -Action {
            param($metadata,$verifiedPath,$reader)
            return @{status='existing';target_path=$verifiedPath;version=$metadata.version;architecture=$architecture;sha256=$plan.sha256;manifest_url=$plan.manifest_url}
        }
    } finally { $stream.Dispose() }
}

function Read-NodeCachePointer([string]$CacheRoot) {
    $path=Join-Path $CacheRoot '.node-runtime/current.json'
    try {
        $item=Get-Item -LiteralPath $path -Force -ErrorAction Stop
        if ($item -isnot [IO.FileInfo] -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $item.Length -gt 4096) { return $null }
        $inputStream=[IO.File]::Open($item.FullName,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
        try {
            if($inputStream.Length -gt 4096){return $null}
            $reader=[IO.StreamReader]::new($inputStream,[Text.UTF8Encoding]::new($false,$true),$false,1024,$true)
            try{$text=$reader.ReadToEnd()}finally{$reader.Dispose()}
        }finally{$inputStream.Dispose()}
        $options=[Text.Json.JsonDocumentOptions]::new();$options.MaxDepth=4
        $doc=[Text.Json.JsonDocument]::Parse($text,$options)
        try {
            $element=$doc.RootElement
            if ($element.ValueKind -ne [Text.Json.JsonValueKind]::Object) { return $null }
            $properties=@($element.EnumerateObject())
            if ($properties.Count -ne 3 -or (@($properties.Name|Sort-Object) -join '|') -cne 'entry|schema|tier') { return $null }
            if ($element.GetProperty('schema').GetString() -cne 'audios-yb/node-cache/v1') { return $null }
            $tier=$element.GetProperty('tier').GetRawText()
            $entry=$element.GetProperty('entry').GetString()
            if ($tier -cnotin @('0','1') -or $entry -cnotmatch '\Av[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}-(x64|x86|arm64)-[0-9a-f]{64}\z') { return $null }
            $base=if($tier -ceq '0'){$CacheRoot}else{Join-Path $CacheRoot '.node-runtime-recovery'}
            return @{entry=$entry;tier=[int]$tier;target_path=(Join-Path (Join-Path (Join-Path $base '.node-runtime') $entry) 'node.exe')}
        } finally { $doc.Dispose() }
    } catch { return $null }
}

function Write-NodeCachePointer([string]$CacheRoot,[hashtable]$Runtime,[int]$Tier) {
    $directory=Join-Path $CacheRoot '.node-runtime'
    $path=Join-Path $directory 'current.json'
    if (Test-Path -LiteralPath $path) {
        # An unrecognised pre-existing file is not ours to replace.
        if ($null -eq (Read-NodeCachePointer -CacheRoot $CacheRoot)) { return }
    }
    if (-not [IO.Directory]::Exists($directory)) { [void][IO.Directory]::CreateDirectory($directory) }
    $directoryInfo=Get-Item -LiteralPath $directory -Force -ErrorAction Stop
    if($directoryInfo -isnot [IO.DirectoryInfo] -or ($directoryInfo.Attributes -band [IO.FileAttributes]::ReparsePoint)){return}
    $entry=[IO.Path]::GetFileName([IO.Path]::GetDirectoryName($Runtime.target_path))
    $text=@{schema='audios-yb/node-cache/v1';tier=$Tier;entry=$entry}|ConvertTo-Json -Compress
    $temp=Join-Path $directory ('.node-current.'+[guid]::NewGuid().ToString('N')+'.tmp')
    $owned=$false
    try {
        $writer=[IO.File]::Open($temp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None);$owned=$true
        try { $bytes=[Text.UTF8Encoding]::new($false).GetBytes($text);$writer.Write($bytes,0,$bytes.Length);$writer.Flush($true) }
        finally { $writer.Dispose() }
        [IO.File]::Move($temp,$path,[IO.File]::Exists($path));$owned=$false
    } finally { if($owned){[IO.File]::Delete($temp)} }
}

function Resolve-NodeRuntime {
    [CmdletBinding()]
    param([string]$Root,[string]$CacheRoot=$Root,[object]$Invoker=$null,
          [Net.Http.HttpMessageHandler]$Handler=$null,[string[]]$CandidatePaths)
    if (-not $IsWindows) { throw 'Bootstrap Node implementado somente para Windows.' }
    if ($null -eq $Invoker) {
        $Invoker={param($exe,$argv,$seconds)
            if($argv.Count -ne 1 -or $argv[0] -cne '--version' -or $seconds -ne 15){throw 'Contrato de invocacao Node invalido.'}
            Invoke-NodeVersionProcess -Executable $exe
        }
    }
    if ($Invoker -isnot [scriptblock]) { throw 'Invoker deve ser scriptblock.' }
    $Root=[IO.Path]::GetFullPath($Root);$CacheRoot=[IO.Path]::GetFullPath($CacheRoot)
    if (-not $PSBoundParameters.ContainsKey('CandidatePaths')) {
        $CandidatePaths=@((Join-Path $Root 'node.exe'))
        $found=@(Get-Command -Name node.exe -CommandType Application -ErrorAction SilentlyContinue|Select-Object -First 1)
        if($found.Count){$CandidatePaths+=$found[0].Path}
    }
    $CandidatePaths=@($CandidatePaths|Where-Object {-not [string]::IsNullOrWhiteSpace($_)})
    if ($CandidatePaths.Count -gt 2) { throw 'No maximo dois candidatos Root/PATH.' }
    $seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $diagnostics=[Collections.Generic.List[string]]::new();$manifests=@{}
    $pointer=Read-NodeCachePointer -CacheRoot $CacheRoot
    $candidates=@($CandidatePaths)
    if($null -ne $pointer){$candidates+=$pointer.target_path}
    foreach($candidate in $candidates) {
        if([string]::IsNullOrWhiteSpace($candidate) -or -not $seen.Add($candidate)){continue}
        try {
            $runtime=Find-VerifiedExistingNodeRuntime -Path $candidate -Invoker $Invoker -Handler $Handler -ManifestCache $manifests
            if($null -ne $runtime){$runtime.diagnostics=@($diagnostics);return $runtime}
        } catch { $diagnostics.Add('Candidato Node nao validado: '+$_.Exception.Message) }
    }
    $architecture=[Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
    $descriptor=Get-NodeReleaseDescriptor -Architecture $architecture -Handler $Handler
    $paths=Get-NodeRuntimeCachePaths -Root $CacheRoot -Descriptor $descriptor -Architecture $architecture
    $tier=0
    try { $runtime=Get-OrInstallNodeRuntimeCache -Root $CacheRoot -Descriptor $descriptor -Architecture $architecture -Invoker $Invoker -Handler $Handler }
    catch {
        # Only occupied cache paths justify another location, never a repeated download on identical inputs.
        if (-not ((Test-Path -LiteralPath $paths.target_path) -or [IO.File]::Exists($paths.cache_root) -or [IO.File]::Exists($paths.entry_root))) { throw }
        $diagnostics.Add('Cache primario preservado: '+$_.Exception.Message)
        $recovery=Join-Path $CacheRoot '.node-runtime-recovery'
        if(Test-Path -LiteralPath $recovery){
            $item=Get-Item -LiteralPath $recovery -Force -ErrorAction Stop
            if($item -isnot [IO.DirectoryInfo] -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Cache de recuperacao ocupado; preservado.'}
        }else{[void][IO.Directory]::CreateDirectory($recovery)}
        $runtime=Get-OrInstallNodeRuntimeCache -Root $recovery -Descriptor $descriptor -Architecture $architecture -Invoker $Invoker -Handler $Handler
        $tier=1
    }
    try { Write-NodeCachePointer -CacheRoot $CacheRoot -Runtime $runtime -Tier $tier }
    catch { $diagnostics.Add('Ponteiro de cache nao atualizado: '+$_.Exception.Message) }
    $runtime.diagnostics=@($diagnostics)
    return $runtime
}
