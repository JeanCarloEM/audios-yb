# Rascunhos de testes preservados

Estes dois arquivos ja existiam como fontes nao rastreadas. Foram arquivados com extensao `.txt`, mantendo seus bytes, para preservar o trabalho sem inclui-los na descoberta de testes `*.tests.ps1`. Nao constituem testes aceitos nem comprovacao de funcionalidades adicionais.

- `complete_audio_codecs.tests.ps1.txt`: bootstrap incompleto; exige `FixtureRoot`, carrega funcoes e define auxiliares, mas nao contem casos de verificacao.
- `marcador_mp3.tests.ps1.txt`: ensaio anterior de MP3, sem timeout de processo, com captura sequencial de stdout/stderr e recibo fora da pasta temporaria. Nao foi executado nesta revisao. O fluxo versionado `tests/marcador_remux.tests.ps1` usa fixture independente e captura delimitada; a integracao CLI e coberta pelos testes documentados no README principal.

Os handoffs `tests/.runtime-*.txt` e o player auxiliar local `ffplay.exe` ficam preservados em seus locais e ignorados pelo Git. Nao foram apagados nem incorporados como dependencias. O player nao consta do manifesto de ferramentas verificadas e nao e chamado pelo codigo do projeto.

SHA-256 conferidos antes/depois do arquivamento; `.gitattributes` preserva os bytes no Git:

- `complete_audio_codecs.tests.ps1.txt`: `a1ee09ab4d9a81eb2bc1bf1993a1c24f1f6459b670e72e5af00218ac72087846`.
- `marcador_mp3.tests.ps1.txt`: `ba3817ecf0ae7437fefbb5eb8b427ba7533f8423d78ffa25190033abf7165cb6`.
