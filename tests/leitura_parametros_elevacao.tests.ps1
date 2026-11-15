#requires -Version 7.0
$ErrorActionPreference='Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/plataforma/windows/leitura_parametros_elevacao.ps1')
$checks=0
function Assert($ok,$why){if(!$ok){throw $why};$script:checks++}
function MustReject($value){$failed=$false;try{$null=ConvertFrom-ElevationParameterPayload -Payload $value}catch{$failed=$true};Assert $failed 'Entrada inválida deve falhar'}
$envelope1 = @{
    version = 1
    parameters = @{
        Csv = "C:\pasta [1]\a 'b' `"c`" & `$literal; arquivo.csv"
        Destino = "C:\áudio 日本語\linha`nseguinte"
        Marcador = ([string][char]0)+'texto'
        Interativo = [Management.Automation.SwitchParameter]::new($true)
        NaoInterativo = [Management.Automation.SwitchParameter]::new($false)
        Nullable = $null
        Bool = $false
        MaxTentativas = [int]2147483647
        ErrorAction = [Management.Automation.ActionPreference]::Stop
    }
}
$bytes1 = [Text.Encoding]::UTF8.GetBytes([Management.Automation.PSSerializer]::Serialize($envelope1, 4))
$payload1 = [Convert]::ToBase64String($bytes1)
$result1 = ConvertFrom-ElevationParameterPayload -Payload $payload1
Assert ($result1 -is [hashtable] -and $result1.Count -eq 9) 'Fixture1: retorno mapa novo com 9 chaves'
Assert ($result1['Csv'] -ceq $envelope1.parameters['Csv']) 'Fixture1: preserva Csv literal'
Assert ($result1['Destino'] -ceq $envelope1.parameters['Destino']) 'Fixture1: preserva Destino Unicode/quebralinha'
Assert ($result1['Marcador'] -ceq $envelope1.parameters['Marcador']) 'Fixture1: preserva NUL string'
Assert ($result1['Interativo'] -is [Management.Automation.SwitchParameter] -and $result1['Interativo'].IsPresent -eq $true) 'Fixture1: preserva switch true'
Assert ($result1['NaoInterativo'] -is [Management.Automation.SwitchParameter] -and $result1['NaoInterativo'].IsPresent -eq $false) 'Fixture1: preserva switch false'
Assert ($null -eq $result1['Nullable']) 'Fixture1: preserva null'
Assert ($result1['Bool'] -is [bool] -and $result1['Bool'] -eq $false) 'Fixture1: preserva bool false'
Assert ($result1['MaxTentativas'] -is [int] -and $result1['MaxTentativas'] -eq [int]2147483647) 'Fixture1: preserva Int32 MaxValue'
Assert ($result1['ErrorAction'] -is [int] -and $result1['ErrorAction'] -eq 1) 'Fixture1: ErrorAction desserializado como Int32==Stop'
$envelope2 = @{
    version = 1
    parameters = @{}
}
$bytes2 = [Text.Encoding]::UTF8.GetBytes([Management.Automation.PSSerializer]::Serialize($envelope2, 4))
$payload2 = [Convert]::ToBase64String($bytes2)
$result2 = ConvertFrom-ElevationParameterPayload -Payload $payload2
Assert ($result2 -is [hashtable] -and $result2.Count -eq 0) 'Fixture2: mapa vazio válido'
$compat=ConvertFrom-ElevationParameterPayload (ConvertTo-ElevationParameterPayload $envelope1.parameters)
Assert ($compat.Count -eq 9 -and $compat.Csv -ceq $envelope1.parameters.Csv -and $compat.NaoInterativo.IsPresent -eq $false) 'Compatibilidade produtor'
$bound=& {param([Management.Automation.ActionPreference]$a) $a} $compat.ErrorAction
Assert ($bound -eq [Management.Automation.ActionPreference]::Stop) 'Binding ErrorAction preservado'
$before=$envelope1.parameters.Csv;$result1.Csv='alterado'
Assert ($envelope1.parameters.Csv -ceq $before) 'Não modifica mapa original'
function EncodeEnvelope($envelope){[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes([Management.Automation.PSSerializer]::Serialize($envelope, 4)))}
MustReject (EncodeEnvelope $null)
MustReject (EncodeEnvelope @())
MustReject (EncodeEnvelope @{Version=1;parameters=@{}})
MustReject (EncodeEnvelope @{version='1';parameters=@{}})
MustReject (EncodeEnvelope @{version=$true;parameters=@{}})
MustReject (EncodeEnvelope @{version=$null;parameters=@{}})
MustReject (EncodeEnvelope @{version=1;parameters=$null})
MustReject (EncodeEnvelope @{version=1;parameters='x'})
MustReject (EncodeEnvelope @{version=1;parameters=@{'bad key'=1}})
$many=@{}
foreach($n in 0..64){$many['P'+$n]='x'}
MustReject (EncodeEnvelope @{version=1;parameters=$many})
MustReject (EncodeEnvelope @{version=1;parameters=@{Bad=[long]1}})
MustReject (EncodeEnvelope @{version=1;parameters=@{Bad=[pscustomobject]@{value=1}}})
$bigEnvelope=@{version=1;parameters=@{Big=('x'*1048577)}}
MustReject (EncodeEnvelope $bigEnvelope)
MustReject '!!!'
$badBytes = [byte[]](0xFF,0xFE,0xFD,0xFC)
$badPayload = [Convert]::ToBase64String($badBytes)
MustReject $badPayload
$badXmlBytes = [Text.Encoding]::UTF8.GetBytes('<a>')
$badXmlPayload = [Convert]::ToBase64String($badXmlBytes)
MustReject $badXmlPayload
$DTD = '<!DOCTYPE x [<!ENTITY y "texto">]><x>&y;</x>'
$DTDBytes = [Text.Encoding]::UTF8.GetBytes($DTD)
$DTDPayload = [Convert]::ToBase64String($DTDBytes)
MustReject $DTDPayload
$deep = '<a>' + ('<b>' * 17) + '</b>' * 17 + '</a>'
$deepBytes = [Text.Encoding]::UTF8.GetBytes($deep)
$deepPayload = [Convert]::ToBase64String($deepBytes)
MustReject $deepPayload
$validEnvelope = @{version=1;parameters=@{}}
$validPayload = EncodeEnvelope $validEnvelope
MustReject ($validPayload + "`n")
$duplicate=[Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
$duplicate.Add('Csv','a')
$duplicate.Add(('Csv'.ToLowerInvariant()),'b')
MustReject (EncodeEnvelope @{version=1;parameters=$duplicate})
MustReject $null
MustReject 42
MustReject ''
MustReject ('A'*1398105)
MustReject ([Convert]::ToBase64String([byte[]]::new(1048577)))
MustReject (EncodeEnvelope @{version=1;parameters=@{};extra=1})
MustReject (EncodeEnvelope @{version=2;parameters=@{}})
MustReject (EncodeEnvelope @{version=1;Parameters=@{}})
MustReject (EncodeEnvelope @{version=[long]1;parameters=@{}})
MustReject (EncodeEnvelope @{version=1;parameters=@{('a'*129)='x'}})
Write-Output "LEITURA_PARAMETROS_ELEVACAO_PASS checks=$checks; somente leitura/deserialização, sem UAC/processo/arquivo"
