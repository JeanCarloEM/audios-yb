# Reorganização dos scripts

## Escopo e invariantes

A migração estrutural está concluída: somente `baixar_audios_ytdlp.ps1` permanece na raiz; os 99 auxiliares de produção estão em `src/`, por responsabilidade. Caminhos de dados, executáveis, parâmetros e política de áudio permanecem preservados. Consulte o [mapa de responsabilidades](estrutura.md).

O teste `tests/estrutura_repositorio.tests.ps1` comparou os 100 arquivos de produção com a fonte Git anterior à reorganização (`73d2f04`), permitindo somente substituições de caminhos de módulos e normalização de BOM/fim de linha. Conferiu também sintaxe, inventário, único principal na raiz e 107 imports canônicos. Essa comparação usa uma referência independente da implementação reorganizada.

## Unidades validadas

- Vocais: `src/audio/vocais/`; dois módulos preservados integralmente; CLI direta, bloqueio vocal e inicialização aprovados.
- Busca e seleção: `src/selecao/`; quatro módulos preservados integralmente; onze testes de contrato, CLI direta, Force e sete cenários de cache aprovados.
- Áudio: `src/audio/editorial/`, `src/audio/nomeacao/` e `src/audio/validacao/`; quinze módulos preservados integralmente. Dezessete testes de componentes e a CLI Force passaram. Fixtures copiam os auxiliares atuais mantendo a hierarquia.
- Ferramentas: dezoito módulos Node, trinta e três módulos FFmpeg e sete módulos yt-dlp organizados por descoberta, release, transporte, validação e instalação. Os roteiros pertinentes passaram após adequação dos imports e das cópias de teste, incluindo bootstrap simulado e encaminhamento de argumentos.
- Plataforma e infraestrutura: sete módulos Windows e três de layout/acesso. Passaram os testes de caminhos, permissões, contratos de elevação e processo filho de fixture; não houve solicitação real de UAC.
- Aquisição, aplicação, integridade e publicação: autenticação e os sete auxiliares restantes foram realocados; a execução dessa última unidade teve 28 de 30 roteiros aprovados. As duas falhas legadas são discriminadas abaixo.

## Distribuição e fluxos finais

`tests/distribuicao_fixture.tests.ps1` verificou cópia dos 100 arquivos com SHA-256 igual à fonte, hierarquia preservada, repetição idempotente, raiz de dados correta e preservação de arquivo preexistente divergente. O suporte comum das fixtures copia a árvore completa, sem achatar os auxiliares.

`tests/estrutura_cli.tests.ps1` publicou AAC em uma nova distribuição com caminho contendo acento e caracteres japoneses, executada de outro diretório com CSV-isca. Conferiu uma aquisição, zero perguntas, ausência de aprovação humana inventada e hash da fonte preservado. Na segunda execução, de outro diretório e sem transporte disponível, conferiu resultado existente, zero downloads, zero consultas remotas e arquivo inalterado. FFmpeg/ffprobe e mídia são reais; aquisição remota e respostas são simuladas.

`tests/integracao_portatil.tests.ps1` passou com a árvore completa: destino padrão/relativo/absoluto, dois diretórios de execução, CSV automático, URL canônica e argumentos em processo real. A dependência ausente foi simulada sem rede: o preflight de escrita cria `destino/.controle`, mas a falha encerra antes de iniciar `estado.json`. A assertiva anterior de ausência de diretório foi alinhada a essa ordem de startup já existente, sem mudar produção.

As referências de cópia em `tests/preflight_entradas.tests.ps1` e `tests/linux_integracao.tests.ps1` também foram adequadas e tiveram sintaxe conferida. Esses dois roteiros completos não foram executados no fechamento; isso não é registrado como aprovação.

## Limitações da suíte legada

A suíte de áudio não está integralmente aprovada. O teste positivo de MP3 falhou por não carregar `Test-AllowedAudioCodec`; a mesma falha foi reproduzida numa cópia isolada do commit anterior à migração de áudio, `1fe30c4`.

A definição de `Test-FinalAudio` foi comparada entre essa referência e o código atual: permanece idêntica. Um probe no runtime confirmou, em ambos, recusa de MP3 e aceitação de AAC/M4A e AC3 acima do piso exigido. A reorganização não amplia essa política.

Quatro testes de marcador também não carregam `Invoke-Ytdlp`. Três testes CLI legados esperam publicação de MP3 e chegam à recusa técnica do formato. Esses resultados são registrados como limitações de validação, sem remover assertivas ou modificar o núcleo para satisfazê-los.

Na unidade de execução/integridade/publicação, 28 de 30 testes passaram, incluindo os quatro cenários Force, bootstrap, cache offline, CLI AAC e recuperação V3. `intencao_registro_plano` e `intencao_retomada_lote` continuam falhando com fixtures MP3 legadas; o primeiro não carrega `Test-AllowedAudioCodec`. Esses dois resultados não são registrados como aprovação.

As provas usam Windows/PowerShell 7, mídia sintética, FFmpeg/ffprobe reais e transporte remoto simulado. Não certificam outros sistemas nem disponibilidade de serviços externos.
