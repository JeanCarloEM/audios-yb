#requires -Version 7.0
$ErrorActionPreference='Stop'
Set-StrictMode -Version 1
$root=Split-Path $PSScriptRoot -Parent
foreach($file in @('src/selecao/selecao_automatica.ps1','src/selecao/consulta_busca.ps1','src/selecao/selecao_forcada.ps1','src/selecao/prova_forcada.ps1')){. (Join-Path $root $file)}
$script:checks=0
function Assert($ok,$why){if(-not $ok){throw $why};$script:checks++}
function Copy-Proof($p){ConvertFrom-Json (ConvertTo-Json $p -Depth 12 -Compress) -AsHashtable}
$id='TestVideo01';$artist='Banda A';$song='Canção Um'
$url='https://www.youtube.com/results?search_query=Banda%20A%20Can%C3%A7%C3%A3o%20Um'
$candidates=@(@{id=$id;titulo='Banda A - Canção Um';canal='Coletânea'},@{id='NextVideo02';titulo='Banda A - Canção Um';canal='Outro'})
$info=@{id=$id;title='Banda A - Canção Um';channel='Coletânea'}
$argsNew=@{VideoId=$id;SourceUrl=$url;Artist=$artist;Song=$song;Candidates=$candidates;Info=$info}
function Resolve-Proof($proof){Resolve-ForcedAudioSelectionProof -VideoId $id -SourceUrl $url -Artist $artist -Song $song -StoredProof $proof}
$inputBefore=ConvertTo-Json $argsNew -Depth 10 -Compress
$p=New-ForcedAudioSelectionProof @argsNew
Assert ($p.Count -eq 7 -and $p.versao -is [int] -and $p.versao -eq 4) 'schema v4'
Assert ($p.tipo -ceq 'selecao_tecnica' -and $p.criterio -ceq 'busca_forcada_primeiro_coerente') 'criterio'
Assert ($p.video_id -ceq $id -and $p.candidatos.Count -eq 2 -and $p.candidatos[0].id -ceq $id) 'primeiro candidato'
Assert ($p.referencia.url_original -ceq $url -and $p.referencia.consulta -ceq 'Banda A Canção Um') 'origem independente'
Assert ($p.metadados.title -ceq $info.title -and $p.metadados.channel -ceq $info.channel) 'metadados'
Assert ((ConvertTo-Json $argsNew -Depth 10 -Compress) -ceq $inputBefore) 'entrada alterada'
$q=Resolve-Proof (Copy-Proof $p)
Assert ($null -ne $q) 'roundtrip'
$q.metadados.title='mutado';$q.candidatos[0].titulo='mutado'
Assert ($p.metadados.title -ceq 'Banda A - Canção Um' -and $p.candidatos[0].titulo -ceq 'Banda A - Canção Um') 'alias'
foreach($field in @('sem_vocais_conferido','artista_musica_conferidos','versao_conferida','aprovacao_musical')){Assert (-not $p.ContainsKey($field)) 'atestado inventado'}
foreach($change in @(@{key='versao';value='4'},@{key='versao';value=4.0},@{key='versao';value=$true},@{key='criterio';value='busca_exata_canal_artista_unica'},@{key='tipo';value='humana'},@{key='video_id';value='testVideo01'})){
 $bad=Copy-Proof $p;$bad[$change.key]=$change.value;Assert ($null -eq (Resolve-Proof $bad)) 'campo adulterado'
}
foreach($level in @('root','metadados','referencia','candidato')){
 foreach($mode in @('extra','case','missing')){
  $bad=Copy-Proof $p
  $dict=switch($level){root{$bad} metadados{$bad.metadados} referencia{$bad.referencia} candidato{$bad.candidatos[0]}}
  $key=switch($level){root{'versao'} metadados{'id'} referencia{'artista'} candidato{'titulo'}}
  if($mode -eq 'extra'){$dict['extra']='x'}elseif($mode -eq 'missing'){$dict.Remove($key)}else{$value=$dict[$key];$dict.Remove($key);$dict[$key.ToUpperInvariant()]=$value}
  Assert ($null -eq (Resolve-Proof $bad)) 'forma nao canonica'
 }
}
foreach($context in @(@{VideoId='testVideo01';Artist=$artist;Song=$song;SourceUrl=$url},@{VideoId=$id;Artist='Outra';Song=$song;SourceUrl=$url},@{VideoId=$id;Artist=$artist;Song='Outra';SourceUrl=$url},@{VideoId=$id;Artist=$artist;Song=$song;SourceUrl=($url+'&extra=1')})){
 Assert ($null -eq (Resolve-ForcedAudioSelectionProof @context -StoredProof $p)) 'contexto externo'
}
$bad=Copy-Proof $p;$bad.referencia.consulta='Outra';Assert ($null -eq (Resolve-Proof $bad)) 'consulta adulterada'
foreach($variant in @('id_info','tipo_info','posterior','consulta','url','vazio','malformado')){
 $argsBad=@{VideoId=$id;SourceUrl=$url;Artist=$artist;Song=$song;Candidates=$candidates;Info=$info}
 switch($variant){
  id_info{$argsBad.Info=@{id='NextVideo02';title=$info.title;channel=$info.channel}}
  tipo_info{$argsBad.Info=@{id=$id;title=123;channel=$info.channel}}
  posterior{$argsBad.VideoId='NextVideo02';$argsBad.Info=@{id='NextVideo02';title=$info.title;channel=$info.channel}}
  consulta{$argsBad.SourceUrl='https://www.youtube.com/results?search_query=outra%20consulta'}
  url{$argsBad.SourceUrl='https://example.invalid/results?search_query=Banda'}
  vazio{$argsBad.Candidates=@()}
  malformado{$argsBad.Candidates=@(@{id=123;titulo='x';canal='y'})}
 }
 $failed=$false;try{$null=New-ForcedAudioSelectionProof @argsBad}catch [ArgumentException]{$failed=$true}
 Assert $failed ('new aceita '+$variant)
}
"FORCED_PROOF_PASS checks=$script:checks"
