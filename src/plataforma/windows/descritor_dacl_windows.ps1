#requires -Version 7.0
function ConvertTo-WindowsBasicDaclInput {
    [CmdletBinding()]
    param(
        [Parameter(Position=0)][AllowNull()][object]$SecurityDescriptor,
        [Parameter(Position=1)][AllowNull()][object]$DesiredAccess
    )
    if (-not $IsWindows) { throw [PlatformNotSupportedException]::new("Descritores Windows exigem Windows.") }
    if ($null -eq $SecurityDescriptor -or $null -eq $DesiredAccess) { throw 'SecurityDescriptor e DesiredAccess não podem ser nulos.' }
    if ($SecurityDescriptor -isnot [byte[]]) { throw 'SecurityDescriptor deve ser byte[].' }
    if ($DesiredAccess -isnot [uint32]) { throw 'DesiredAccess deve ser UInt32.' }
    if ($DesiredAccess -eq 0 -or (([long]$DesiredAccess -band [long]4278190080) -ne 0)) { throw "DesiredAccess deve ser máscara concreta não zero." }
    $buffer = $SecurityDescriptor
    $len = $buffer.Length
    if ($len -lt 20 -or $len -gt 65536) { throw 'SecurityDescriptor deve ter entre 20 e 65536 bytes.' }
    $clone = New-Object byte[] ($len)
    [Array]::Copy($buffer, $clone, $len)
    $parseBuffer = New-Object byte[] ($len)
    [Array]::Copy($clone, $parseBuffer, $len)
    $sd = New-Object Security.AccessControl.RawSecurityDescriptor($parseBuffer, 0)
    if (($sd.ControlFlags -band [Security.AccessControl.ControlFlags]::SelfRelative) -eq 0) { throw 'SecurityDescriptor deve estar em formato relativo.' }
    if ($null -eq $sd.Owner -or $null -eq $sd.Group) { throw 'Owner e Group devem ser não nulos.' }
    if ($sd.BinaryLength -ne $len) { throw 'BinaryLength deve coincidir com o tamanho do buffer.' }
    if ($null -eq $sd.DiscretionaryAcl) { throw 'DiscretionaryAcl deve ser não nula.' }
    if ($null -ne $sd.SystemAcl) { throw 'SystemAcl não deve estar presente.' }
    foreach ($ace in $sd.DiscretionaryAcl) {
        $type = $ace.AceType
        if ($type -ne [Security.AccessControl.AceType]::AccessAllowed -and $type -ne [Security.AccessControl.AceType]::AccessDenied) { throw 'ACE deve ser AccessAllowed ou AccessDenied.' }
        $mask = [long]$ace.AccessMask
        $mask = $mask -band [long]4278190080
        if ($mask -ne 0) { throw 'Mask ACE deve ter byte alto zero.' }
    }
    $output = New-Object byte[] ($sd.BinaryLength)
    $sd.GetBinaryForm($output, 0)
    return @{descriptor = $output; desired_access = [uint32]$DesiredAccess}
}
