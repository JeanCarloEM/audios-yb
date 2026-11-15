#requires -Version 7
function Get-NodeFileVersionHint {
 [CmdletBinding()]
 param([AllowNull()][object]$VersionInfo)
 if($null -eq $VersionInfo){return $null}
 $numbers=New-Object System.Collections.Generic.List[int]
 foreach($name in @('ProductMajorPart','ProductMinorPart','ProductBuildPart','ProductPrivatePart')){
  $property=$VersionInfo.PSObject.Properties[$name]
  if($null -eq $property -or $property.Value -isnot [int]){return $null}
  $value=$property.Value
  if($value -lt 0 -or $value -gt 9999){return $null}
  $numbers.Add($value)
 }
 if($numbers[0] -lt 22 -or $numbers[3] -ne 0){return $null}
 # Metadata is only a version hint: callers must verify official bytes before execution.
 return 'v'+(($numbers[0..2]|ForEach-Object {$_.ToString([Globalization.CultureInfo]::InvariantCulture)}) -join '.')
}