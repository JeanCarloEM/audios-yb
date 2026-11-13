#requires -Version 7.0
. (Join-Path $PSScriptRoot 'descritor_dacl_windows.ps1')
. (Join-Path $PSScriptRoot 'authz_nativo_windows.ps1')
function Get-WindowsDescriptorDaclAccess {
    [CmdletBinding()]
    param(
        [Parameter(Position=0)][AllowNull()][object]$SecurityDescriptor,
        [Parameter(Position=1)][AllowNull()][object]$DesiredAccess
    )
    $inputData=ConvertTo-WindowsBasicDaclInput -SecurityDescriptor $SecurityDescriptor -DesiredAccess $DesiredAccess
    $identity = $null; $rm = $null; $ctx = $null
    try {
        Initialize-WindowsAuthzNative
        $identity = [Security.Principal.WindowsIdentity]::GetCurrent([Security.Principal.TokenAccessLevels]::Query)
        if (-not $identity) { throw [ComponentModel.Win32Exception]::new([Runtime.InteropServices.Marshal]::GetLastWin32Error()) }
        if (-not [AudiosYb.Security.AuthzNativeV1.Native]::AuthzInitializeResourceManager(1, [IntPtr]::Zero, [IntPtr]::Zero, [IntPtr]::Zero, 'AudiosYb', [ref]$rm)) { throw [ComponentModel.Win32Exception]::new([Runtime.InteropServices.Marshal]::GetLastWin32Error()) }
        if (-not [AudiosYb.Security.AuthzNativeV1.Native]::AuthzInitializeContextFromToken(0, $identity.AccessToken, $rm, [IntPtr]::Zero, [AudiosYb.Security.AuthzNativeV1.Luid]::new(), [IntPtr]::Zero, [ref]$ctx)) { throw [ComponentModel.Win32Exception]::new([Runtime.InteropServices.Marshal]::GetLastWin32Error()) }
        $grantBuffer, $saclBuffer, $errorBuffer = [IntPtr]::Zero, [IntPtr]::Zero, [IntPtr]::Zero
        try {
            $grantBuffer = [Runtime.InteropServices.Marshal]::AllocHGlobal(4); [Runtime.InteropServices.Marshal]::WriteInt32($grantBuffer, 0)
            $saclBuffer = [Runtime.InteropServices.Marshal]::AllocHGlobal(4); [Runtime.InteropServices.Marshal]::WriteInt32($saclBuffer, 0)
            $errorBuffer = [Runtime.InteropServices.Marshal]::AllocHGlobal(4); [Runtime.InteropServices.Marshal]::WriteInt32($errorBuffer, 0)
            $request = [AudiosYb.Security.AuthzNativeV1.AccessRequest]::new()
            $request.DesiredAccess = $inputData.desired_access
            $reply = [AudiosYb.Security.AuthzNativeV1.AccessReply]::new()
            $reply.ResultListLength = 1
            $reply.GrantedAccessMask = $grantBuffer
            $reply.SaclEvaluationResults = $saclBuffer
            $reply.Error = $errorBuffer
            $result = [AudiosYb.Security.AuthzNativeV1.Native]::AuthzAccessCheck(0, $ctx, [ref]$request, [IntPtr]::Zero, $inputData.descriptor, [IntPtr]::Zero, 0, [ref]$reply, [IntPtr]::Zero)
            if (-not $result) { throw [ComponentModel.Win32Exception]::new([Runtime.InteropServices.Marshal]::GetLastWin32Error()) }
            $granted = [uint32]([long][Runtime.InteropServices.Marshal]::ReadInt32($grantBuffer) -band [long]4294967295)
            $errorVal = [uint32]([long][Runtime.InteropServices.Marshal]::ReadInt32($errorBuffer) -band [long]4294967295)
            return @{
                platform = 'Windows'
                token_scope = 'current'
                model = 'authz-basic-dacl-v1'
                desired_access = [uint32]([long]$inputData.desired_access -band [long]4294967295)
                granted_access = $granted
                access_error = $errorVal
            }
        }
        finally {
            if ($grantBuffer -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::FreeHGlobal($grantBuffer) }
            if ($saclBuffer -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::FreeHGlobal($saclBuffer) }
            if ($errorBuffer -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::FreeHGlobal($errorBuffer) }
        }
    }
    finally {
        if ($null -ne $ctx) { $ctx.Dispose() }
        if ($null -ne $rm) { $rm.Dispose() }
        if ($null -ne $identity) { $identity.Dispose() }
    }
}
