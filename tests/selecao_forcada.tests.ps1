$ErrorActionPreference='Stop'
Set-StrictMode -Version 1
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'src/selecao/selecao_automatica.ps1')
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'src/selecao/selecao_forcada.ps1')
$script:checks=0
function Assert($ok,$msg){if(-not $ok){throw $msg};$script:checks++}
function Pick($items){Select-ForcedAudioCandidate -Items $items -Artist 'Banda A' -Song 'Canção Um'}
$a=@{id='TestVideo01';titulo='Canção Um';canal='Banda A';score=9}
$b=@{id='NextVideo02';titulo='Banda A Canção Um';canal='Outro';score=8}
$before=ConvertTo-Json @($a,$b) -Depth 5 -Compress
$p=Pick @($a,$b)
Assert ($p.id -ceq 'TestVideo01') 'primeiro elegivel'
Assert ((Pick @($b,$a)).id -ceq 'NextVideo02') 'ordem recebida'
Assert ($p.Count -eq 3 -and $p.ContainsKey('id') -and $p.ContainsKey('titulo') -and $p.ContainsKey('canal')) 'campos falsos'
Assert (-not [object]::ReferenceEquals($p,$a)) 'alias'
$p.titulo='alterado'
Assert ((ConvertTo-Json @($a,$b) -Depth 5 -Compress) -ceq $before) 'mutacao'
foreach($bad in @(@{id=123;titulo='Canção Um';canal='Banda A'},@{id='curto';titulo='Canção Um';canal='Banda A'},@{id="TestVideo01
";titulo='Canção Um';canal='Banda A'},@{id='TestVideo01';titulo=12;canal='Banda A'},@{id='TestVideo01';titulo='Canção Um';canal=$true},@{id='TestVideo01';titulo='';canal='Banda A'},@{id='TestVideo01';titulo='Canção Um'},@{id='TestVideo01';titulo='Canção Uma';canal='Banda A'},@{id='TestVideo01';titulo='Canção Um';canal='Banda AB'},'objeto')){
 Assert ($null -eq (Pick @($bad))) 'entrada invalida aceita'
 Assert ((Pick @($bad,$a)).id -ceq 'TestVideo01') 'nao ignora invalida'
}
Assert ($null -eq (Pick @())) 'lista vazia'
Assert ($null -eq (Pick $null)) 'lista nula'
Assert ($null -eq (Select-ForcedAudioCandidate -Items @($a) -Artist '' -Song 'Canção Um')) 'artista vazio'
Assert ($null -eq (Select-ForcedAudioCandidate -Items @($a) -Artist 'Banda A' -Song '!!!')) 'musica normalizada vazia'
Assert ((Select-ForcedAudioCandidate -Items @($a) -Artist 'banda a' -Song 'cancao um').id -ceq 'TestVideo01') 'acentos'
$ordered=[ordered]@{id='TestVideo01';titulo='Canção Um';canal='Banda A'}
Assert ((Pick @($ordered)).id -ceq 'TestVideo01') 'IDictionary ordenado'
$punct=@{id='TestVideo01';titulo='Banda-A / Canção-Um';canal='Outro'}
Assert ((Pick @($punct)).id -ceq 'TestVideo01') 'separadores canonicos'
"FORCED_SELECTION_PASS checks=$script:checks"
