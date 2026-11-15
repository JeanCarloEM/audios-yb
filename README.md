## Execucao atual: PowerShell 7+

A reorganizacao estrutural foi validada em Windows/PowerShell 7; veja [resultados e limites atuais](docs/reorganizacao-validacao.md). Os relatos de ensaios anteriores abaixo preservam seu escopo historico: nao significam aprovacao integral da suite atual nem nova homologacao Linux/macOS.

~~~powershell
pwsh -NoProfile -File ./baixar_audios_ytdlp.ps1
~~~

Sem -Csv, procura junto do script um unico CSV com as colunas obrigatorias. Zero ou varios candidatos geram diagnostico, sem escolha arbitraria. Com -Csv, basta nome/caminho relativo a pasta do script; absoluto tambem e aceito. A pasta de execucao nao altera CSV, ferramentas, estado ou destino. Opcionalmente, -Destino escolhe outra raiz de saida: relativo parte da pasta do script, absoluto e aceito, e .controle acompanha essa raiz. Sem -Destino, permanece destino/. O CSV e a fonte canonica das URLs e consultas; nao e reescrito.

Mantenha a arvore src/ integralmente junto do principal; os auxiliares sao carregados de suas pastas canonicas, conforme docs/estrutura.md. Virgula, ponto e virgula e tabulacao, UTF-8 com/sem BOM e cabecalhos entre aspas usam o mesmo leitor na descoberta e importacao.

No Windows, yt-dlp.exe continua obrigatorio junto do script. Linux X64 procura yt-dlp_linux e depois yt-dlp adjacentes; Arm64 procura yt-dlp_linux_aarch64 e depois yt-dlp. macOS procura yt-dlp_macos e depois yt-dlp. Demais arquiteturas/sistemas procuram yt-dlp adjacente. Fora do Windows, a ultima opcao e uma aplicacao yt-dlp no PATH; yt-dlp.exe nao e escolhido como alternativa Unix. Nomes oficiais: https://github.com/yt-dlp/yt-dlp#release-files. O generico pode requerer Python; nao instala ferramentas. O primeiro candidato passa pelo teste real de versao: arquitetura/permissoes/dependencias incompatíveis sao erro, sem substituicao silenciosa. Windows PE e rejeitado fora do Windows. FFmpeg/ffprobe usam nome nativo adjacente e depois PATH. No Windows, o startup prepara Node conforme a secao abaixo; fora do Windows, Node permanece opcional.

### Node no startup Windows

Depois de conferir a escrita no destino, o principal resolve Node uma unica vez e passa seu caminho verificado para `yt-dlp --js-runtimes`. Procura `node.exe` junto do script, a primeira aplicacao correspondente no PATH e o cache privado da raiz de saida (`-Destino` ou `destino/`). Metadados PE fornecem somente uma pista de versao: exige major >=22, SHA-256 correspondente ao `SHASUMS256.txt` oficial dessa versao e `--version` compativel antes de aceitar o candidato. Bytes nao reconhecidos nao sao executados.

Sem candidato valido, seleciona a LTS suportada pelo seletor de releases e instala no cache privado `.node-runtime/`, sem alterar PATH ou instalacao do sistema. Cache ocupado/corrompido e preservado; admite uma localizacao limitada de recuperacao em `.node-runtime-recovery/`. Arquivos alheios, inclusive ponteiro invalido, nao sao substituidos. Falha de rede, verificacao ou escrita encerra o preparo com diagnostico, sem tentativas ilimitadas. A verificacao de um Node existente tambem exige acesso ao manifesto oficial; reuso nao e garantia de funcionamento offline.

Distribua `src/ferramentas/node/` e as demais pastas de `src/`, preservando a hierarquia de descoberta, release, cache e invocacao. `tests/runtime_node.tests.ps1` passou em 40 verificacoes e `tests/bootstrap_node_startup.tests.ps1` em cinco; transporte desses testes e simulado. Um ensaio separado usou descoberta e executavel reais (Node v22.21.0, Windows X64), com manifesto canonico previamente obtido reproduzido no transporte, sem novo download. Limites, auditoria e encaminhamentos estao em [docs/auditoria-startup-localworker.md](docs/auditoria-startup-localworker.md).

O padrao nao consulta perfil, cookie ou executavel de navegador. Conteudo publico e tentado anonimamente. Sessao por navegador e opcional e explicita; arquivo Netscape valido permite autenticacao sem navegador instalado quando indispensavel. Nao ha garantia de acesso a conteudo privado, controles anti-bot ou bloqueios externos, nem autenticacao universal alem dos mecanismos suportados pelo servico.

Validacao Windows/PS7: descoberta em dois diretorios, nomes com espacos/acentos, BOM, tres delimitadores e ambiguidade; argumentos especiais reais; ferramentas reais, PATH vazio, executavel ausente/incompativel; autenticacao simulada, verificacoes de qualidade e execucao unica conforme os registros de cada revisao. No startup atual, a verificacao de escrita pode criar destino/.controle antes da resolucao das dependencias; a falha de yt-dlp encerra sem iniciar estado.json do lote. Testes em tests/*.tests.ps1. O transporte dos testes automatizados do principal e simulado.

Teste real: NBnH864JUZw, URL da ordem 1 do CSV, baixado sem cookies/leitura de navegador/PATH, com Node.js pelo caminho descoberto. Recebeu 6.054.403 bytes WebM/Opus, 48 kHz, dois canais, 339,541 segundos; hash fisico e CSV intacto conferidos. Arquivo isolado em tests/.runtime-real-anonymous-b1d41a9962b2493faebdcb6c236f69d3/NBnH864JUZw.webm. Comprova transporte nesta maquina; nao certifica procedencia historica, publicacao M4A/MP3, qualidade auditada nem conclusao dos 372 itens.

Validacao Linux realizada em Ubuntu WSL 24.04.1 x86_64, PowerShell 7.6.9 e ferramentas ELF reais: sete roteiros passaram (ambiente, contrato/descoberta de evidencias, aprovacao musical, ordenacao, descoberta de ferramentas e qualidade com 24 verificacoes). A integracao adicional conferiu 372 registros e URLs/ordem contra o CSV canonico, publicou MP3 sintetico 192 kbps com hash preservado, reutilizou sem novo download e rejeitou PE antes de criar destino. Usou cwd externo e nomes com espacos/acentos, sem perguntas/cookies/navegador; metadados e transporte foram simulados. Nao houve novo download remoto. Binarios em /mnt/d ficaram em disk sleep/p9_client_rpc; as mesmas ferramentas funcionaram em /tmp nativo. Preparo e teste usaram a mesma chamada WSL, com provas arquivadas no workspace antes de encerrar; nao se presume persistencia de /tmp. Isso comprova esse escopo Linux, sem homologar toda montagem, arquitetura ou macOS. Validacoes PS5.1 antigas sao historicas; o principal exige PS7+.
## Audio com procedencia e minimo de 128 kbps

```powershell
pwsh -NoProfile -File .\baixar_audios_ytdlp.ps1 -Csv .\coletanea_uber_instrumental_candidatas.csv
```

O padrao processa o que for possivel sem perguntas. URLs diretas com ID literal e buscas com um unico candidato exato podem usar selecao tecnica, sem confirmacao humana de musica, versao ou vocais. Ambiguidades que exigem escolha permanecem pendentes sem autorizacao explicita.

Para aprovar automaticamente candidatos coerentes e prosseguir com seus downloads na mesma chamada, use `-Force`. Nao exige previa de pendencias, consentimento por item ou `-AprovacoesCsv`. A busca escolhe o primeiro candidato coerente na ordem ja classificada e registra candidatos, criterio, metadados e URL original. Registros antigos podem ser reautorizados, sempre conferindo contexto, procedencia e integridade.

**Nao ha detector de vocais integrado. `-Force` autoriza a escolha; nao comprova identidade musical, versao ou ausencia de vocais.** `-PreferenciaVocal` expressa a preferencia; `nao_verificado` continua significando desconhecido. Nenhuma ausencia de deteccao e convertida em prova de instrumentalidade. O modulo de decisao preserva a rejeicao de uma conclusao incompatível vinculada ao SHA-256 da fonte.

`-Interativo` continua disponivel para escolher e confirmar durante a chamada. `-NaoInterativo` permanece compativel. `-Force` e `-Interativo`, ou `-Interativo` e `-NaoInterativo`, sao mutuamente exclusivos e rejeitados antes de criar o destino. Nenhum modo pede caminho JSON.

O script nao solicita caminho JSON. Sem -EvidenciasJson, descobre manifestos JSON adjacentes ao script e em destino/.controle, sem recursao e ignorando *.exemplo.json e JSON sem campos de evidencia. Valida esquema, documento local e hashes antes de aceitar cada manifesto. Duplicatas identicas sao reunidas; evidencias conflitantes para a mesma fonte sao excluidas. Ausencia ou rejeicao de evidencia preserva a fonte baixada, registra pendente_qualidade e continua o lote, sem inventar procedencia. -EvidenciasJson continua opcional para indicar um manifesto explicitamente; aprovacoes existentes podem usar -AprovacoesCsv.

Mantenha `src/aplicacao/execucao_unica.ps1`, `src/integridade/evidencias_fonte.ps1` e os demais helpers na arvore `src/` distribuida com o principal. Para `-Force` e reuso de suas provas, inclua `src/selecao/selecao_forcada.ps1` e `src/selecao/prova_forcada.ps1`, preservando os diretorios. A descoberta de evidencias funciona em todos os modos; nenhum documento de origem e criado automaticamente. Evidencia tecnica ausente continua gerando pendencia de qualidade, inclusive com `-Force`.

Mantenha yt-dlp.exe compativel junto do script; FFmpeg/ffprobe usam a descoberta nativa descrita acima. Node.js segue o preparo Windows ou a descoberta opcional Unix descritos acima. As ferramentas Windows versionadas sao yt-dlp 2026.10.26 e FFmpeg/ffprobe 9.0.2 (build Gyan, fornecedor indicado em https://ffmpeg.org/download.html). Seus hashes estao em `ferramentas.json`; `yt-dlp.exe` esta no Git convencional e `ffmpeg.exe`/`ffprobe.exe` no Git LFS, conforme `.gitattributes`.

### Preservacao e reproducao do repositorio

Instale Git LFS antes de clonar. Em uma copia existente, execute na raiz do repositorio:

```powershell
git lfs install --local
git lfs pull
$manifesto = Get-Content -LiteralPath ./ferramentas.json -Raw | ConvertFrom-Json
foreach ($arquivo in $manifesto.hashes_sha256.PSObject.Properties) {
    $hash = (Get-FileHash -LiteralPath $arquivo.Name -Algorithm SHA256).Hash
    if ($hash -ine $arquivo.Value) { throw "SHA-256 divergente: $($arquivo.Name)" }
}
```

`git lfs pull` requer acesso ao remoto que armazena os objetos LFS; ponteiros sem os objetos nao sao executaveis utilizaveis. Ao publicar commits com esses binarios, preserve tambem seus objetos LFS. Nao substitua os executaveis sem verificar versao, testes e hashes do manifesto.

O `.gitignore` exclui `/destino/` (downloads, estado, cache, relatorios e lock de cada lote), `/tests/.runtime-*/` (fixtures e copias temporarias dos testes), `/tests/.runtime-*.txt` (handoffs operacionais), os caches Node na raiz (`/.node-runtime/` e `/.node-runtime-recovery/`) e `/ffplay.exe` (player auxiliar local, sem dependencia no codigo ou origem validada no manifesto). Esses arquivos continuam no disco. Nao ha exclusao geral por extensao nem do restante de `tests/`: fontes, configuracoes, CSVs, executaveis, arquivos de referencia e evidencias revisadas podem ser versionados. `coletanea_uber_instrumental_candidatas.csv` permanece obrigatoriamente rastreado, com seu conteudo preservado.

`tests/amostra-real.csv` preserva a entrada de um item; `tests/execucao-real.log` e `auditoria_128.log` preservam evidencias historicas revisadas, antes ocultas pelas regras gerais. Registram bloqueio anti-bot e pendencias, nao uma nova execucao nem downloads concluidos. Os caminhos de workspace nesses logs sao referencias historicas, nao dependencias. Novas evidencias uteis devem ser revisadas e guardadas fora das arvores de execucao; nunca inclua cookies, sessoes, tokens ou credenciais no commit.

Somente M4A (AAC/ALAC) e MP3 genuinos podem ser publicados em `destino/`. Fontes comprimidas declaradas ou medidas abaixo de 128 kbps sao rejeitadas. A medicao soma bytes e duracoes dos pacotes de audio, sem contar o tamanho do conteiner como bitrate de audio. Variacao entre pacotes e registrada, sem pressupor que seja prova de VBR ou fidelidade. Fontes realmente sem perdas sao tratadas separadamente; o resultado final tambem exige media medida >=128 kbps, sem padding artificial; um FLAC/ALAC derivado de audio inferior nao recupera qualidade.

Todos os nativos admissiveis precedem remux e transcodificacao. Entre nativos comprimidos, o alvo e o bitrate mais proximo de 128 kbps, sempre por cima. Um nativo de 192/256 kbps nao e recodificado para diminuir tamanho. Sem nativo admissivel, AAC/ALAC/MP3 em outro conteiner usam copia do fluxo quando possivel; outros codecs usam AAC excepcionalmente. A conversao tenta 128 kbps e so sobe para 136/160 se a media medida ficar abaixo do minimo. Em remux/transcodificacao, a fonte permanece no controle; no caminho nativo os mesmos bytes podem ser movidos ao destino final, sem novo download. Duracao, canais, amostragem, codec, conteiner, extensao e decodificacao completa sao conferidos antes de publicar.

## Evidencia da fonte

Bitrate, espectrograma e metadados isolados nao provam ausencia de compressao anterior nem equivalencia perceptual entre codecs. Sem documentacao de procedencia suficiente, o resultado e `pendente_qualidade`, mesmo que a medicao ultrapasse 128 kbps. O programa verifica a vinculacao criptografica dos documentos e da fonte; a veracidade do historico exige auditoria externa. Nao preencha o manifesto a partir apenas do bitrate anunciado pelo YouTube.

Copie `evidencias.exemplo.json` para `evidencias.json` e substitua os campos por dados reais de uma auditoria de origem. Cada entrada vincula `video_id`, `formato_id` e SHA-256 do arquivo fonte ao documento que demonstra sua cadeia de geracao e compressao. O documento local tambem precisa ter SHA-256 conferido. `qualidade` admite `perdas_verificadas` ou `sem_perdas_verificada`. `bitrate_minimo_historico_kbps` e o menor bitrate de qualquer etapa comprimida com perdas do historico, nao o bitrate final; zero so e cabivel em uma cadeia integralmente sem perdas documentada. Uma etapa de 92/96 kbps impede conformidade mesmo apos recodificacao a 320 kbps ou empacotamento sem perdas.

A fonte recebida fica em `destino/.controle/fontes/VIDEO/FORMATO.ext`; seu hash e a analise ficam no estado/relatorio, inclusive quando rejeitada. A evidencia precisa corresponder exatamente a esses bytes. Nao ha garantia automatica de qualidade perceptual fornecida por FFmpeg ou pelo manifesto.

## Auditoria e reutilizacao opcional

```powershell
pwsh -NoProfile -File .\baixar_audios_ytdlp.ps1 -Csv .\coletanea_uber_instrumental_candidatas.csv -SomenteAuditarExistentes
```

Esse comando audita o estado local sem consultas remotas. Downloads legados sem conformidade comprovada sao preservados em `destino/.controle/legado/`, com hash e historico, e deixam de contar como concluidos. A migracao e idempotente. Com evidencia real, uma execucao normal pode reavaliar as fontes. Mantenha `estado.json` para preservar rastreabilidade e impedir duplicacoes.

Sem `-Force`, buscas ambiguas conservam a pendencia ou a escolha interativa; aprovacoes humanas validas podem vir de `-AprovacoesCsv`. Com `-Force`, a escolha e autorizada automaticamente sem preencher confirmacoes humanas. A opcao nao dispensa procedencia, codec, bitrate, duracao, decodificacao ou integridade, nem resolve bloqueios de acesso. `-ReavaliarPendentes` atualiza buscas; `-Force` pode tentar a selecao diretamente, sem exigir essa rodada previa. Falhas transitorias usam as tentativas configuradas; acesso/anti-bot e registrado sem prometer contorno. A politica Bypass vale apenas para o processo chamado.

`destino/.controle/relatorio.csv` e `pendencias.csv` refletem o CSV atual; `estado.json` guarda origem, analises, evidencia, conversao, hashes e rejeicoes por formato. Arquivos de trabalho e resultados nao admissiveis ficam fora dos resultados finais.

## Marcador de coletanea em MP3

~~~powershell
pwsh -NoProfile -File ./baixar_audios_ytdlp.ps1 -Marcador '  MINHA COLETÂNEA  '
~~~

`-Marcador` e opcional e nao exige caminhos adicionais do usuario. Distribua `src/audio/editorial/editorial_audio.ps1` e suas dependencias na arvore `src/`; o helper e carregado somente quando o valor nao e vazio. Sem marcador ou com apenas espacos, o fluxo anterior permanece. O CSV de entrada continua sendo a fonte canonica das URLs.

Em novos MP3 admissiveis, o valor e normalizado em Unicode NFC, trim e capitalizacao invariante (`Minha coletânea`). FFmpeg copia o audio e os metadados para um candidato ID3v2.3 separado; ffprobe relê o campo adicional `format.tags.marcador_coletanea`. Antes de publicar, o script exige tags restantes preservadas, mesmo payload comprimido SHA-256, codec/duracao/canais/amostragem/bitrate medido compativeis e decodificacao integral. A auditoria guarda o hash da fonte e o hash dos bytes finais separadamente. Falha editorial preserva o audio admissivel e registra limitacao.

No reuso, o mesmo marcador ja existente e apenas confirmado, sem reescrever ou duplicar o audio. Se o campo estiver ausente ou tiver valor diferente, o arquivo publicado permanece intacto: esta versao registra `limitacao` em `marcador_reuso` do registro e acrescenta o motivo ao relatorio. A aplicacao posterior a arquivo ja publicado e o acrescimo de multiplos valores ainda nao estao disponiveis.

Escopo comprovado: Windows/PowerShell 7, MP3 e leitura por FFmpeg/ffprobe. Marcador em M4A, exibicao em players GUI e execucao deste enriquecimento em Linux/macOS nao foram homologados. A opcao nao substitui aprovacao musical, evidencia de origem ou disponibilidade do servico. Nomeacao musical e metatags editoriais gerais sao opcionais; a publicacao possui journal e retomada nos limites documentados abaixo. Capa e aderencia integral ao RCF continuam pendentes.

Verificacao: `tests/marcador_cli.tests.ps1` e executavel com `pwsh -NoProfile -File ./tests/marcador_cli.tests.ps1`. Ele reutiliza o harness de execucao unica com midia/ferramentas/provas sinteticas reais e transporte/aprovacoes simulados, verifica publicacao e duas retomadas offline (igual/conflitante), hash/tamanho do estado, campo lido e CSV preservado. Tambem passaram cinco cenarios de publicacao e as 24 verificacoes de qualidade existentes. Os testes de helpers com `-FixtureRoot` dependem da fixture e do executor de producao preparados pelo wrapper; nao sao comandos avulsos sem essa preparacao.

## Verificacao executada

O principal atual requer PowerShell 7+. Nesta revisao, testes locais em Windows/PowerShell 7 verificaram: fontes de 96 kbps, bitrate inflado, VBR nominal superior com media inferior a 128, MP3 CBR 128, nativo 192 preservado byte a byte, FLAC documentado convertido, Opus documentado convertido, remux AAC, extensao falsa, corrupcao, ordenacao dos formatos, truncamento perante a duracao esperada e migracao/reexecucao de legado. O roteiro `tests/qualidade.tests.ps1` esta versionado. A suite atual passou nas 24 verificacoes em PowerShell 7 apos a integracao do marcador. O fluxo principal tambem foi exercitado com transporte simulado e documento/hash reais da fixture, incluindo publicacao e reexecucao sem duplicacao.

As fixtures sinteticas tem historico conhecido porque sao geradas localmente para o teste. Isso nao comprova a procedencia dos videos reais do CSV. A aprovacao manual de identidade e a autenticidade de documentos externos nao foram homologadas por esses testes.

O teste tests/execucao_unica.tests.ps1 verifica o fluxo principal em copias isoladas no PowerShell 7: CSV descoberto automaticamente a partir de outro diretorio, quatro respostas de selecao/aprovacao e nenhuma pergunta de caminho. Manifesto local valido junto do script ou no controle permite auditoria e publicacao na mesma chamada; ausencia de manifesto em lote de dois registros e documento com hash invalido preservam a fonte e registram pendencias sem publicar. O caso NaoInterativo confirma zero downloads/perguntas sem aprovacao. A fixture MP3 e sintetica e o hash esperado vem de sua geracao independente; FFmpeg/ffprobe reais. Dados remotos e transporte sao simulados: nao homologa disponibilidade nem procedencia dos videos reais. Selecao e as tres confirmacoes usam -Interativo; cenarios adicionais verificam o padrao sem flags e conflito de modos antes de efeitos.

## Autenticacao do YouTube

Mantenha `src/aquisicao/autenticacao_ytdlp.ps1` na arvore `src/` distribuida com o principal. Para usar uma sessao escolhida explicitamente desde o inicio:

~~~powershell
.\baixar_audios_ytdlp.ps1 -Csv .\coletanea_uber_instrumental_candidatas.csv -CookiesNavegador chrome
~~~

O parametro -CookiesArquivo 'C:\caminho\youtube-cookies.txt' aceita cookies Netscape exportados da sessao autorizada, como alternativa a -CookiesNavegador. Os dois parametros sao mutuamente exclusivos. Nao compartilhe o conteudo dos cookies em relatorios ou chats.

Se ocorrer login/anti-bot ou Failed to decrypt with DPAPI, o modo interativo pede uma sessao opcional: arquivo:CAMINHO ou navegador:NOME. O mesmo pedido e repetido dentro da execucao atual, com uma unica recuperacao global e no maximo tres entradas invalidas. Vazio cancela. -NaoInterativo nao pergunta nem escolhe sessao automaticamente; parametros explicitos continuam disponiveis. Persistindo o bloqueio, as demais consultas sao suspensas.

No teste real desta maquina, a extracao direta do Chrome falhou com DPAPI antes do download. Esse caminho ainda depende de uma sessao utilizavel; nao e comprovado pelos testes com transporte simulado. A correcao nao modifica a protecao do navegador. A alternativa por arquivo exige cookies validos e pode continuar sujeita a restricoes do YouTube. Consulte a [FAQ oficial](https://github.com/yt-dlp/yt-dlp/wiki/FAQ#how-do-i-pass-cookies-to-yt-dlp) e o [registro do erro DPAPI](https://github.com/yt-dlp/yt-dlp/issues/10927).

O teste tests/autenticacao.tests.ps1 cobre argv, cabecalho Netscape, recuperacao limitada na mesma chamada, reutilizacao da sessao, cancelamento, modo nao interativo, HTTP 429 e DPAPI, com respostas remotas simuladas. Qualidade, auditoria e publicacao continuam exigindo as evidencias descritas acima.


## Publicacao com checkpoint e retomada

Depois das validacoes de identidade, aprovacao musical, procedencia e audio, o fluxo principal grava uma intencao imutavel em destino/.controle/publicacoes_pendentes/ e confirma sua referencia, com hash externo, no estado em disco antes de mover o resultado. A publicacao valida novamente os dados e o audio, move sem sobrescrever, salva o resultado e somente entao remove a referencia pendente. O journal permanece como evidencia; sua presenca isolada nao autoriza recuperar um arquivo.

Na inicializacao seguinte, as referencias persistidas sao reconciliadas antes da auditoria de legado. Falhas preservam os arquivos e ficam como pendente_auditoria, sem repetir formatos/downloads do mesmo item naquela execucao. A auditoria protege os arquivos vinculados; referencia cujo destino nao possa ser identificado exige preservacao conservadora. -SomenteAuditarExistentes preserva as pendencias, sem concluir publicacao. Nao apague estado/lock como procedimento de recuperacao. Isso nao garante recuperacao de toda falha de armazenamento ou janela de crash.

Evidencias Windows: tests/publicacao_produtor_cli.tests.ps1 verificou referencia duravel antes do movimento, publicacao normal, falha real de I/O apos o movimento e retomada offline sem novo transporte/perguntas. tests/publicacao_retomada_cli.tests.ps1 verificou recuperacao na inicializacao e protecao durante auditoria. tests/estado_duravel.tests.ps1 verificou serializacao recusada antes de efeitos, escrita/substituicao e preservacao de temporario alheio em colisao real de CreateNew; o controle negativo detectou o escritor anterior a correcao f303115. Midia, ferramentas e filesystem reais; transporte e confirmacoes musicais simulados.

A versao 7ad976f foi tambem executada no Ubuntu WSL 24.04.1, PS7.6.9, com ferramentas ELF em /tmp: referencia/journal/hash, publicacao MP3 sintetica, reuso sem novo download, CSV canonico de 372 linhas e rejeicao de PE foram confirmados. As provas locais ficam em tests/.runtime-publication-linux-current/ (ignorado pelo Git). A correcao posterior f303115 de propriedade do temporario foi testada no Windows; nao foi reexecutada nesse ensaio Linux. Nao houve novo download remoto nem homologacao de macOS ou aderencia integral ao RCF.

## Nomeação musical opcional

O padrão continua sendo `-ModeloNome Legado`: `Ordem - Artista - Musica [ID].ext`, a partir do CSV canônico. Para selecionar a convenção musical, declare as colunas cujo significado foi conferido. Quando `Musica` contém o título musical:

```powershell
pwsh -NoProfile -File ./baixar_audios_ytdlp.ps1 -ModeloNome Musical -ColunaTitulo Musica
```

`-ColunaAutor`, `-ColunaTrack` e `-ColunaTitulo` recebem nomes literais de colunas do mesmo CSV; a comparação distingue maiúsculas/minúsculas. Autor e faixa não mapeados são omitidos. Não se presume que `Artista` seja compositor nem que `Ordem` seja faixa: qualquer equivalência exige declaração e conferência. Os componentes presentes seguem `Autor - Track - Titulo [ID].ext`, com sanitização e limites de caminho existentes.

`-LarguraTrack` é opcional: aceita 1..145, preenche zeros somente quando informada e nunca trunca números maiores. Sem largura, não há padding automático. Em modo Musical, título insuficiente ou mapeamento inválido mantém o nome legado e registra `nomeacao.pendente_editorial=true`. O estado e o journal guardam o modelo, as colunas declaradas e o motivo. Arquivos válidos já publicados conservam nome e áudio mesmo com opções diferentes no reuso.

Mantenha `src/audio/nomeacao/` na distribuicao para usar Musical; seu carregamento continua condicional. Isso não muda a descoberta do CSV, sua função canônica para URLs, as aprovações ou a qualidade exigida, nem grava tags ou capas.

Verificação Windows/PowerShell 7+: cinco cenários de publicação, journal e reuso offline preservaram nome e hashes de CSV/áudio, sem novo transporte ou perguntas no reuso. Foi usada mídia MP3 sintética real com transporte e confirmações simulados. Esses novos parâmetros não foram ensaiados em Linux/macOS; não houve novo download remoto nem comprovação de 372 downloads.

## Metatags editoriais opcionais

<!-- metatags-cli-doc-v1 -->
Use -Metatags para habilitar o enriquecimento de novos MP3. O padrao e desabilitado. Os parametros abaixo recebem nomes literais de colunas do CSV, com comparacao Ordinal; colunas opcionais nao declaradas sao omitidas.

| Parametro | Coluna padrao | Tag MP3 |
| --- | --- | --- |
| -ColunaArtistaTag | Artista | artist |
| -ColunaTituloTag | Musica | title |
| -ColunaAlbumTag | nao definida | album |
| -ColunaTrackTag | nao definida | track |
| -ColunaAutorTag | nao definida | composer |

Exemplo com as colunas existentes no CSV canonico:

```powershell
pwsh -NoProfile -File ./baixar_audios_ytdlp.ps1 -Metatags
```

Para album, faixa e compositor, declare colunas que realmente existam e tenham esse significado. Nao se presume compositor=Artista ou faixa=Ordem. Distribua `src/audio/editorial/` preservando a hierarquia de `src/`.

O candidato preserva tags existentes e payload comprimido. Conflito, valor invalido ou falha tecnica preserva o audio admissivel e registra limitacao, sem sobrescrever tags conflitantes. Os hashes da fonte e dos bytes finais ficam separados; o recurso combina-se com marcador e nomeacao Musical. Arquivos validos ja publicados nao sao retagados no reuso, mesmo com -Metatags ou mudanca de CSV/opcoes. Sem -Metatags, mantem-se o comportamento anterior.

Verificacao: tests/metatags_cli.tests.ps1 e tests/metatags_marcador_nomeacao_cli.tests.ps1 passaram em dois casos cada, normal e falha real de I/O apos o movimento, com journal e reuso offline sem novo transporte. Escopo Windows/PowerShell 7; midia, FFmpeg e ffprobe reais, transporte e aprovacoes simulados. Nao comprova Linux/macOS, players GUI, novo download remoto, 372 downloads ou aderencia integral ao RCF. Capa continua indisponivel.

## Falha e retomada dos relatorios

<!-- reports-io-evidence-v1 -->
No Windows/PowerShell 7, tests/relatorios_falha_io.tests.ps1 usa as funcoes e a chamada de relatorios do finally extraidas por AST do principal. Bloqueio real de relatorio.csv com FileShare.None provoca IOException antes da abertura: os tres CSVs sentinela conservam seus hashes, o modelo de aprovacao permanece ausente e os snapshots da fixture em memoria e JSON ficam intactos. Depois de liberar o bloqueio, a chamada real gera os quatro CSVs com os valores esperados e confirmacoes humanas vazias, sem aviso.

O ensaio usa fixture isolada e nao executa downloads. Nao comprova falha durante uma escrita ja iniciada, atomicidade conjunta dos CSVs, reinicio completo do processo ou outros sistemas.

## Execucao sem perguntas e aprovacao forcada

<!-- no-download-guidance-v1 -->
Para autorizar escolhas automaticamente, sem perguntas nem confirmacoes por item:

```powershell
pwsh -NoProfile -File ./baixar_audios_ytdlp.ps1 -Force
```

A aprovacao forcada nao e uma verificacao de vocais. Fonte ausente ou reprovada, evidencia insuficiente e acesso bloqueado continuam impedindo a publicacao. Para escolher e confirmar pessoalmente, use:

    pwsh -NoProfile -File ./baixar_audios_ytdlp.ps1 -Interativo

O modo assistido nao preenche aprovacoes sozinho. Candidatos incoerentes ou inexistentes exigem revisar a consulta ou o link; `-Force` nao inventa uma correspondencia. Nenhum dos modos garante superar restricoes externas ou comprovar instrumentalidade.

Audios ja presentes em `.controle/fontes/<VideoId>/<Formato>.<ext>` sao priorizados entre os formatos admissiveis e reaproveitados antes de chamar o transporte. A ordem e preservada dentro dos grupos presentes/ausentes; um formato ausente nao provoca download quando outra fonte aprovada ja pode ser usada. Registro de ID/formato, tamanho e SHA-256 conserva a rastreabilidade. Hash anterior divergente, arquivo redirecionado, truncamento ou outra falha tecnica preservam o arquivo e impedem sua publicacao. A fonte aprovada segue o processamento/conversao existente; no caminho nativo, os mesmos bytes podem ser movidos ao destino final, sem novo download.

## Estrutura e verificacao do fluxo de selecao

O principal permanece em `./baixar_audios_ytdlp.ps1`. Ele é o único script na raiz; todos os auxiliares de produção ficam em `src/`, agrupados por responsabilidade:

~~~text
src/
  aplicacao/        # execução e interação
  aquisicao/        # autenticação
  audio/            # editorial, nomeacao, validacao e vocais
  ferramentas/      # inventário, Node, yt-dlp e FFmpeg
  infraestrutura/   # layout e acesso a diretórios
  integridade/      # evidências e manifestos
  plataforma/       # permissões e elevação Windows
  publicacao/       # journal e recuperação
  selecao/          # consultas, candidatos e provas
~~~

Distribua `src/` integralmente junto do principal. Imports internos são relativos aos módulos; dados e executáveis continuam ligados à pasta do principal. O diretório de execução não muda essa raiz. Veja [o mapa de responsabilidades](docs/estrutura.md) e [os resultados de validação](docs/reorganizacao-validacao.md). Testes permanecem em `tests/`, documentação em `docs/`.

Os testes `selecao_forcada.tests.ps1` e `prova_forcada.tests.ps1` verificam contratos puros. `force_busca_cli.tests.ps1`, `force_legado_cli.tests.ps1`, `reuso_fonte_force_cli.tests.ps1` e `force_contrato_cli.tests.ps1` exercitam o principal com midia/FFmpeg/ffprobe reais e transporte/respostas simulados. O caso vocal injeta apenas no harness uma conclusao sintetica vinculada ao hash; nao instala nem homologa um detector.

Escopo: Windows/PowerShell 7. Nao comprova disponibilidade/procedencia dos videos reais, downloads do CSV completo, nem esta alteracao em Linux/macOS.
