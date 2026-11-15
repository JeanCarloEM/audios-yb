#requires -Version 7.0
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
. (Join-Path $repo 'src/ferramentas/node/invocacao_versao_node.ps1')
$script:Checks=0
function Assert($ok,$why){if(!$ok){throw $why};$script:Checks++}
function MustFail([scriptblock]$action,[string]$why){$failed=$false;try{$null=& $action}catch{$failed=$true};Assert $failed $why}
$exe='C:\Program Files\PowerShell\7\pwsh.exe'
$t=$null;$e=$null;$a=[Management.Automation.Language.Parser]::ParseFile((Join-Path $repo 'src/ferramentas/node/invocacao_versao_node.ps1'),[ref]$t,[ref]$e)
$f=@($a.FindAll({param($n)$n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -ceq 'Invoke-NodeVersionProcess'},$false))
$factory='$p = New-Object System.Diagnostics.Process'
if($e.Count -or $f.Count -ne 1 -or ([regex]::Matches($f[0].Extent.Text,[regex]::Escape($factory))).Count -ne 1){throw 'Process factory ambigua'}
$watchFactory='[Diagnostics.Stopwatch]::StartNew()'
if(([regex]::Matches($f[0].Extent.Text,[regex]::Escape($watchFactory))).Count -ne 1){throw 'Watch factory ambigua'}
$probe=$f[0].Extent.Text.Replace('function Invoke-NodeVersionProcess {','function Invoke-NodeVersionProbe {').Replace($factory,'$p = $script:FakeNodeProcess').Replace($watchFactory,'(New-NodeProbeWatch)')
. ([scriptblock]::Create($probe))
function New-NodeProbeWatch {return [pscustomobject]@{ElapsedMilliseconds=[int]$script:ProbeElapsed}}
function New-FakeProcess {
 $p=[pscustomobject]@{StartInfo=$null;StandardOutput=[IO.StringReader]::new('fake-version');StandardError=[IO.StringReader]::new('');ExitCode=[int]0;Disposed=$false;Killed=$false;Started=$false;Waits=[Collections.Generic.List[int]]::new()}
 $p|Add-Member ScriptMethod Start {if($script:ThrowStart){throw 'controlled-start'};$this.Started=$true;$script:CapturedPsi=$this.StartInfo;return $true}
 $p|Add-Member ScriptMethod WaitForExit {param([int]$ms)$this.Waits.Add($ms);return $script:ExitReady}
 $p|Add-Member ScriptMethod Kill {$this.Killed=$true}
 $p|Add-Member ScriptMethod Dispose {$this.Disposed=$true;$this.StandardOutput.Dispose();$this.StandardError.Dispose()}
 return $p
}
$oldOptions=[Environment]::GetEnvironmentVariable('NODE_OPTIONS','Process')
$oldProbe=[Environment]::GetEnvironmentVariable('NODE_CUSTOM_PROBE','Process')
try{
 # Somente o ambiente deste processo isolado de teste; restaurado no finally.
 [Environment]::SetEnvironmentVariable('NODE_OPTIONS','probe-only','Process')
 [Environment]::SetEnvironmentVariable('NODE_CUSTOM_PROBE','marker','Process')
 $script:ProbeElapsed=0;$script:ThrowStart=$false;$script:ExitReady=$true;$script:FakeNodeProcess=New-FakeProcess
 $r=Invoke-NodeVersionProbe -Executable $exe
 Assert ($r -is [hashtable] -and (($r.Keys|Sort-Object)-join '|') -ceq 'code|err|out|timeout' -and $r.code -is [int] -and $r.code -eq 0 -and $r.timeout -is [bool] -and -not $r.timeout -and $r.out -ceq 'fake-version' -and $r.err -ceq '') 'Contrato do processo'
 Assert ($script:CapturedPsi.FileName -ceq $exe -and $script:CapturedPsi.ArgumentList.Count -eq 1 -and $script:CapturedPsi.ArgumentList[0] -ceq '--version') 'Argv fixo sem shell'
 Assert (-not $script:CapturedPsi.UseShellExecute -and $script:CapturedPsi.CreateNoWindow -and $script:CapturedPsi.RedirectStandardOutput -and $script:CapturedPsi.RedirectStandardError) 'Processo oculto/stdio redirecionado'
 Assert ($script:CapturedPsi.WorkingDirectory -ceq [IO.Path]::GetDirectoryName($exe) -and $script:CapturedPsi.StandardOutputEncoding.WebName -ceq 'utf-8' -and $script:CapturedPsi.StandardErrorEncoding.WebName -ceq 'utf-8') 'CWD e UTF8 explicitos'
 Assert (@($script:CapturedPsi.Environment.Keys|Where-Object {$_.StartsWith('NODE_',[StringComparison]::OrdinalIgnoreCase)}).Count -eq 0) 'Variaveis NODE apenas removidas do filho'
 Assert ([Environment]::GetEnvironmentVariable('NODE_OPTIONS','Process') -ceq 'probe-only' -and [Environment]::GetEnvironmentVariable('NODE_CUSTOM_PROBE','Process') -ceq 'marker') 'Ambiente do chamador preservado'
 Assert ($script:FakeNodeProcess.Disposed -and $script:FakeNodeProcess.Waits[0] -ge 0 -and $script:FakeNodeProcess.Waits[0] -le 15000) 'Dispose e orcamento de espera'
 $script:ExitReady=$false;$script:FakeNodeProcess=New-FakeProcess
 $r=Invoke-NodeVersionProbe -Executable $exe
 Assert ($r.timeout -eq $true -and $r.code -eq -1 -and $r.out -ceq '' -and $r.err.StartsWith('TIMEOUT:',[StringComparison]::Ordinal) -and $script:FakeNodeProcess.Killed -and $script:FakeNodeProcess.Disposed) 'Timeout mata apenas processo proprio e retorna diagnostico'
 $script:ExitReady=$true;$script:ProbeElapsed=15000;$script:FakeNodeProcess=New-FakeProcess
 $script:FakeNodeProcess.StandardOutput.Dispose()
 $script:NeverTask=[Threading.Tasks.TaskCompletionSource[string]]::new().Task
 $reader=[pscustomobject]@{}
 $reader|Add-Member ScriptMethod ReadToEndAsync {return $script:NeverTask}
 $reader|Add-Member ScriptMethod Dispose {}
 $script:FakeNodeProcess.StandardOutput=$reader
 $r=Invoke-NodeVersionProbe -Executable $exe
 Assert ($r.timeout -eq $true -and $r.err -ceq 'TIMEOUT: captura de saida excedeu o limite' -and $script:FakeNodeProcess.Waits[0] -eq 0 -and -not $script:FakeNodeProcess.Killed -and $script:FakeNodeProcess.Disposed) 'Captura pendente nao prolonga orcamento apos processo sair'
 $script:ProbeElapsed=0
 $script:ThrowStart=$true;$script:FakeNodeProcess=New-FakeProcess
 MustFail {Invoke-NodeVersionProbe -Executable $exe} 'Start falho propagado'
 Assert $script:FakeNodeProcess.Disposed 'Dispose tambem se Start falha'
 $script:ThrowStart=$false;$script:ExitReady=$true
 foreach($bad in @($null,42,@($exe),'pwsh.exe',[IO.Path]::GetDirectoryName($exe),(Join-Path $repo 'missing-node-fixture.exe'))){
  $script:FakeNodeProcess=New-FakeProcess
  MustFail {Invoke-NodeVersionProbe -Executable $bad} 'Executable invalido'
  Assert (-not $script:FakeNodeProcess.Started) 'Nao iniciar caminho invalido'
  $script:FakeNodeProcess.Dispose()
 }
 # Processo real benigno conhecido; nao e Node nem candidato de download.
 $r=Invoke-NodeVersionProcess -Executable $exe
 Assert ($r.code -eq 0 -and -not $r.timeout -and $r.out.Trim().StartsWith('PowerShell ',[StringComparison]::Ordinal) -and [string]::IsNullOrWhiteSpace($r.err)) 'Execucao real do substituto --version'
 Assert ([Environment]::GetEnvironmentVariable('NODE_OPTIONS','Process') -ceq 'probe-only') 'Execucao real tambem preserva ambiente do pai'
}finally{
 [Environment]::SetEnvironmentVariable('NODE_OPTIONS',$oldOptions,'Process')
 [Environment]::SetEnvironmentVariable('NODE_CUSTOM_PROBE',$oldProbe,'Process')
}
'NODE_VERSION_PROCESS_PASS checks='+$script:Checks+'; process PSI/timeout simulated and real pwsh --version; no real Node/network; stdout_streaming_cap=false'
