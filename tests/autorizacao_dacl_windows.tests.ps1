#requires -Version 7.0
$ErrorActionPreference='Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/plataforma/windows/autorizacao_dacl_windows.ps1')
$checks=0
function Assert($ok,$why){if(!$ok){throw $why};$script:checks++}
function Descriptor([string]$sddl){$sd=[Security.AccessControl.RawSecurityDescriptor]::new($sddl);$bytes=[byte[]]::new($sd.BinaryLength);$sd.GetBinaryForm($bytes,0);return ,$bytes}
function MustReject($sd,$mask){$failed=$false;try{$null=Get-WindowsDescriptorDaclAccess -SecurityDescriptor $sd -DesiredAccess $mask}catch{$failed=$true};Assert $failed 'Entrada fora do contrato deve falhar'}
# Vetores SDDL independentes: World=WD, masks concretas 1/2; nunca alteram ACL de arquivo.
$allow=Descriptor 'O:SYG:SYD:(A;;0x2;;;WD)'
$before=[Convert]::ToBase64String($allow)
$r=Get-WindowsDescriptorDaclAccess -SecurityDescriptor $allow -DesiredAccess ([uint32]2)
Assert ($r -is [hashtable] -and $r.Count -eq 6 -and $r.platform -ceq 'Windows' -and $r.token_scope -ceq 'current' -and $r.model -ceq 'authz-basic-dacl-v1') 'Fatos limitados ao descritor/token atual'
Assert ($r.desired_access -is [uint32] -and $r.granted_access -is [uint32] -and $r.access_error -is [uint32] -and $r.desired_access -eq 2 -and $r.granted_access -eq 2 -and $r.access_error -eq 0) 'Allow explícito para World'
$r=Get-WindowsDescriptorDaclAccess (Descriptor 'O:SYG:SYD:(D;;0x2;;;WD)') ([uint32]2)
Assert ($r.access_error -eq 5 -and ($r.granted_access -band 2) -ne 2) 'Deny explícito é resposta de acesso, não falha da API'
$r=Get-WindowsDescriptorDaclAccess (Descriptor 'O:SYG:SYD:(A;;0x1;;;WD)') ([uint32]2)
Assert ($r.access_error -eq 5) 'Allow read não concede write'
$r=Get-WindowsDescriptorDaclAccess (Descriptor 'O:SYG:SYD:(A;;0x3;;;WD)') ([uint32]3)
Assert ($r.access_error -eq 0 -and ($r.granted_access -band 3) -eq 3) 'Todos os bits pedidos concedidos'
$r=Get-WindowsDescriptorDaclAccess (Descriptor 'O:SYG:SYD:(D;;0x2;;;WD)(A;;0x1;;;WD)') ([uint32]3)
Assert ($r.access_error -eq 5 -and ($r.granted_access -band 3) -ne 3) 'Direito parcial não equivale ao conjunto completo'
$r=Get-WindowsDescriptorDaclAccess (Descriptor 'O:SYG:SYD:') ([uint32]2)
Assert ($r.access_error -eq 5) 'DACL vazia nega write'
Assert ([Convert]::ToBase64String($allow) -ceq $before) 'Não altera bytes do chamador'
MustReject $null ([uint32]2)
MustReject 'não é byte[]' ([uint32]2)
MustReject ([byte[]]::new(0)) ([uint32]2)
MustReject ([byte[]]::new(20)) ([uint32]2)
MustReject ([byte[]]::new(65537)) ([uint32]2)
MustReject ([byte[]]($allow+[byte]0)) ([uint32]2)
MustReject (Descriptor 'O:SYG:SY') ([uint32]2)
MustReject (Descriptor 'O:SYG:SYD:(A;;0x2;;;WD)S:(ML;;NW;;;HI)') ([uint32]2)
MustReject (Descriptor 'O:SYG:SYD:(OA;;0x2;bf967aba-0de6-11d0-a285-00aa003049e2;;WD)') ([uint32]2)
MustReject (Descriptor 'O:SYG:SYD:(A;;GA;;;WD)') ([uint32]2)
MustReject $allow $null
MustReject $allow 2
MustReject $allow ([uint32]0)
MustReject $allow ([uint32]2147483648)
MustReject $allow ([uint32]33554432)
MustReject $allow ([uint32]16777216)
Write-Output "WINDOWS_BASIC_DACL_PASS checks=$checks; Authz real/token corrente/SDDL em memoria; sem UAC/alterarACL/arquivo"
