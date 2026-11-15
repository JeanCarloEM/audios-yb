# Reorganização dos scripts

## Escopo e invariantes

A migração mantém `baixar_audios_ytdlp.ps1` na raiz e concentra auxiliares em `src/`, por responsabilidade. Caminhos de dados, executáveis, parâmetros e política de áudio permanecem preservados. A reorganização global ainda está em andamento.

## Unidades validadas

- Vocais: `src/audio/vocais/`; dois módulos preservados integralmente; CLI direta, bloqueio vocal e inicialização aprovados.
- Busca e seleção: `src/selecao/`; quatro módulos preservados integralmente; onze testes de contrato, CLI direta, Force e sete cenários de cache aprovados.
- Áudio: `src/audio/editorial/`, `src/audio/nomeacao/` e `src/audio/validacao/`; quinze módulos preservados integralmente. Dezessete testes de componentes e a CLI Force passaram. Fixtures copiam os auxiliares atuais mantendo a hierarquia.

## Limitações da suíte legada

A suíte de áudio não está integralmente aprovada. O teste positivo de MP3 falhou por não carregar `Test-AllowedAudioCodec`; a mesma falha foi reproduzida numa cópia isolada do commit anterior à migração de áudio, `1fe30c4`.

A definição de `Test-FinalAudio` foi comparada entre essa referência e o código atual: permanece idêntica. Um probe no runtime confirmou, em ambos, recusa de MP3 e aceitação de AAC/M4A e AC3 acima do piso exigido. A reorganização não amplia essa política.

Quatro testes de marcador também não carregam `Invoke-Ytdlp`. Três testes CLI legados esperam publicação de MP3 e chegam à recusa técnica do formato. Esses resultados são registrados como limitações de validação, sem remover assertivas ou modificar o núcleo para satisfazê-los.

Na unidade de execução/integridade/publicação, 28 de 30 testes passaram, incluindo os quatro cenários Force, bootstrap, cache offline, CLI AAC e recuperação V3. `intencao_registro_plano` e `intencao_retomada_lote` continuam falhando com fixtures MP3 legadas; o primeiro não carrega `Test-AllowedAudioCodec`. Esses dois resultados não são registrados como aprovação.

As provas usam Windows/PowerShell 7, mídia sintética, FFmpeg/ffprobe reais e transporte remoto simulado. Não certificam outros sistemas nem disponibilidade de serviços externos.
