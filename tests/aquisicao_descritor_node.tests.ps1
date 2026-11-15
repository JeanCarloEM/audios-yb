#requires -Version 7.0
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src/ferramentas/node/aquisicao_descritor_node.ps1')
$script:Checks=0
function Assert($ok,$why){if(!$ok){throw $why};$script:Checks++}
$script:Calls=[Collections.Generic.List[hashtable]]::new()
$synthetic='[{"version":"v22.23.0","lts":"Synthetic","files":["win-x64-exe","win-x86-exe","win-arm64-exe"]}]'
$script:MetaBytes=[Text.Encoding]::UTF8.GetBytes($synthetic)
$script:ManifestBytes=[IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'fixtures/node-v22.23.0-SHASUMS256.selected.txt'))
$manifestOriginal=$script:ManifestBytes
$expectedManifestHash=(Get-FileHash -LiteralPath (Join-Path $PSScriptRoot 'fixtures/node-v22.23.0-SHASUMS256.selected.txt')).Hash.ToLowerInvariant()
# Stub de transporte: bloqueia qualquer rede e recusa qualquer terceira URI.
function Get-NodeReleaseDocumentBytes {
 param([uri]$Uri,[int]$MaxBytes,[int]$TimeoutSeconds,[Net.Http.HttpMessageHandler]$Handler)
 $script:Calls.Add(@{url=$Uri.AbsoluteUri;max=$MaxBytes;timeout=$TimeoutSeconds;handler=$Handler})
 if($Uri.AbsoluteUri -ceq 'https://nodejs.org/dist/index.json'){return ,$script:MetaBytes}
 if($Uri.AbsoluteUri -ceq 'https://nodejs.org/dist/v22.23.0/SHASUMS256.txt'){return ,$script:ManifestBytes}
 throw 'URI inesperada; nenhuma rede permitida'
}
$handler=[Net.Http.HttpClientHandler]::new()
try{
 foreach($item in @(@{arch='X64';sha='17347995af08dadcc73a1a154f0942559fbc3f37b9ba57d4576b4d2bcb2834a2'},@{arch='Arm64';sha='abe829ba4e4fbabdcf3117ac013ecbb61469c2ccebebb87f84b41c7cdd8dfaf9'})){
  $script:Calls.Clear()
  $d=Get-NodeReleaseDescriptor -Architecture $item.arch -Handler $handler -TimeoutSeconds 7
  Assert ($d -is [hashtable] -and (($d.Keys|Sort-Object)-join '|') -ceq 'contract_version|manifest|manifest_sha256|metadata_sha256|metadata_url|release_plan') 'Envelope6'
  Assert ($d.contract_version -is [int] -and $d.contract_version -eq 1) 'Contrato1 explicito'
  Assert ($script:Calls.Count -eq 2 -and $script:Calls[0].url -ceq 'https://nodejs.org/dist/index.json' -and $script:Calls[0].max -eq 2097152 -and $script:Calls[1].url -ceq 'https://nodejs.org/dist/v22.23.0/SHASUMS256.txt' -and $script:Calls[1].max -eq 1048576) 'Ordem e limites dos documentos'
  Assert ($script:Calls[0].timeout -eq 7 -and $script:Calls[1].timeout -eq 7 -and [object]::ReferenceEquals($script:Calls[0].handler,$handler) -and [object]::ReferenceEquals($script:Calls[1].handler,$handler)) 'Encaminhar timeout/handler'
  Assert ($d.metadata_url -ceq 'https://nodejs.org/dist/index.json' -and $d.metadata_sha256 -ceq 'acb87dc8612c8a1f3a7719f873d8669d1045dc5f823cf0c81c3b98b9516de731' -and $d.manifest_sha256 -ceq $expectedManifestHash) 'Hashes dos bytes recebidos, nao de JSON reserializado'
  Assert ($d.manifest -ceq [Text.UTF8Encoding]::new($false,$true).GetString($manifestOriginal) -and $d.release_plan.release_tag -ceq 'v22.23.0' -and $d.release_plan.architecture -ceq $item.arch -and $d.release_plan.sha256 -ceq $item.sha -and $d.release_plan.url -ceq ('https://nodejs.org/dist/v22.23.0/win-'+$item.arch.ToLowerInvariant()+'/node.exe')) 'Plano vinculado a tag e manifesto canonico'
 }
 $handler.UseCookies=$false
}finally{$handler.Dispose()}
function MustFail([object]$arch,[int]$calls){
 $script:Calls.Clear();$failed=$false;try{$null=Get-NodeReleaseDescriptor -Architecture $arch}catch{$failed=$true}
 Assert ($failed -and $script:Calls.Count -eq $calls) 'Falha e ausencia de pedidos posteriores'
}
foreach($bad in @($null,42,@('X64'),'x64','Other')){MustFail $bad 0}
$script:MetaBytes=[Text.Encoding]::UTF8.GetBytes('{}');MustFail 'X64' 1
# UTF-8 invalido dentro de campo ignorado: substituicao permissiva permitiria JSON valido.
$script:MetaBytes=[Text.Encoding]::UTF8.GetBytes($synthetic.Replace('"lts":','"extra":"X","lts":'))
$badIndex=[array]::IndexOf($script:MetaBytes,[byte]88)
if($badIndex -lt 0){throw 'Precondicao UTF8 negativa'}
$script:MetaBytes[$badIndex]=255
MustFail 'X64' 1
$script:MetaBytes=[Text.Encoding]::UTF8.GetBytes($synthetic)
$script:ManifestBytes=[Text.Encoding]::UTF8.GetBytes('malformed')
MustFail 'X64' 2
'NODE_DESCRIPTOR_PASS checks='+$script:Checks+'; stub transport; synthetic index/canonical manifest; no network/binary/signature/installation'
