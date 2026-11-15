#requires -Version 7.0
. (Join-Path $PSScriptRoot '../ffmpeg/validacao/leitura_candidato_ffmpeg.ps1')
function Invoke-WithVerifiedNodeCandidate {
 [CmdletBinding()]
 param(
  [AllowNull()][object]$Path,
  [AllowNull()][object]$ExpectedSize,
  [AllowNull()][object]$ExpectedSha256,
  [AllowNull()][object]$ExpectedVersion,
  [AllowNull()][object]$Invoker,
  [AllowNull()][object]$Action
 )
 if($Invoker -isnot [scriptblock] -or $Action -isnot [scriptblock]){throw 'Invoker e Action devem ser scriptblocks.'}
 if($ExpectedVersion -isnot [string] -or $ExpectedVersion -cnotmatch '\Av(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\z'){throw 'ExpectedVersion invalido.'}
 if([int]($ExpectedVersion.Substring(1).Split('.')[0]) -lt 22){throw 'ExpectedVersion deve ser >=22.'}
 $verifiedNodeVersion=$ExpectedVersion
 $verifiedCandidateInvoker=$Invoker;$verifiedCandidateConsumer=$Action
 Invoke-WithFfmpegCandidateReadLock -Path $Path -ExpectedSize $ExpectedSize -ExpectedSha256 $ExpectedSha256 -Action {
  param($verificationReadStream,$verificationLockedPath)
  $fixedVersionArguments=[string[]]@('--version')
  $verificationReply=& $verifiedCandidateInvoker $verificationLockedPath $fixedVersionArguments 15
  if($verificationReply -isnot [hashtable] -or $verificationReply.code -isnot [int] -or $verificationReply.code -ne 0 -or $verificationReply.timeout -isnot [bool] -or $verificationReply.timeout -or $verificationReply.out -isnot [string] -or $verificationReply.out.Length -gt 256 -or $verificationReply.out.Trim() -cne $verifiedNodeVersion -or $verificationReply.err -isnot [string] -or $verificationReply.err.Length -ne 0){throw 'Invocacao --version falhou ou retornou contrato invalido.'}
  $verificationMetadata=@{contract_version=[int]1;tool='node';version=$verifiedNodeVersion}
  & $verifiedCandidateConsumer $verificationMetadata $verificationLockedPath $verificationReadStream
 }
}