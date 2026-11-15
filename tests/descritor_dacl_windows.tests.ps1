#requires -Version 7.0
$ErrorActionPreference='Stop';$checks=0
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/plataforma/windows/descritor_dacl_windows.ps1')
function Assert($ok,$why){if(!$ok){throw $why};$script:checks++}
function Descriptor([string]$sddl){$sd=[Security.AccessControl.RawSecurityDescriptor]::new($sddl);$bytes=[byte[]]::new($sd.BinaryLength);$sd.GetBinaryForm($bytes,0);return ,$bytes}
function MustReject($sd,$mask){$failed=$false;try{$null=ConvertTo-WindowsBasicDaclInput -SecurityDescriptor $sd -DesiredAccess $mask}catch{$failed=$true};Assert $failed 'Entrada fora do contrato deve falhar'}
# Vetores SDK independentes; nenhum recurso/consulta Authz ou ACL de arquivo.
$allow=Descriptor 'O:SYG:SYD:(A;;0x2;;;WD)';$original=[Convert]::ToBase64String($allow)
$r=ConvertTo-WindowsBasicDaclInput -SecurityDescriptor $allow -DesiredAccess ([uint32]2)
Assert ($r -is [hashtable] -and $r.Count -eq 2 -and $r.descriptor -is [byte[]] -and $r.desired_access -is [uint32] -and $r.desired_access -eq 2) 'Entrada canônica tipada'
Assert (![object]::ReferenceEquals($allow,$r.descriptor) -and [Convert]::ToBase64String($r.descriptor) -ceq $original) 'Novo buffer sem alterar descritor canônico'
$r.descriptor[0]=255
Assert ([Convert]::ToBase64String($allow) -ceq $original) 'Caller independente do buffer retornado'
$empty=Descriptor 'O:SYG:SYD:';$r=ConvertTo-WindowsBasicDaclInput $empty ([uint32]2)
Assert ([Convert]::ToBase64String($r.descriptor) -ceq [Convert]::ToBase64String($empty)) 'DACL vazia permanece válida e vazia'
$deny=Descriptor 'O:SYG:SYD:(D;;0x2;;;WD)';$r=ConvertTo-WindowsBasicDaclInput $deny ([uint32]2)
Assert ([Convert]::ToBase64String($r.descriptor) -ceq [Convert]::ToBase64String($deny)) 'Não remove ACE deny'
$read=Descriptor 'O:SYG:SYD:(A;;0x1;;;WD)';$r=ConvertTo-WindowsBasicDaclInput $read ([uint32]2)
Assert ($r.desired_access -eq 2 -and [Convert]::ToBase64String($r.descriptor) -ceq [Convert]::ToBase64String($read)) 'Validação não inventa concessão nem modifica direito solicitado'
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
Write-Output "WINDOWS_DACL_INPUT_PASS checks=$checks; validacao/copia em memoria; sem Authz/token/UAC/alterarACL"
