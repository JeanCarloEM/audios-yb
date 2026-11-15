# Estrutura do projeto

A entrada pública permanece em `baixar_audios_ytdlp.ps1`, na raiz. Todos os auxiliares de produção estão em `src/`; distribua essa árvore integralmente, sem achatar diretórios.

| Responsabilidade | Caminho canônico |
| --- | --- |
| Execução e interação | `src/aplicacao/` |
| Autenticação da aquisição | `src/aquisicao/` |
| Tags e marcador editorial | `src/audio/editorial/` |
| Nomeação de arquivos | `src/audio/nomeacao/` |
| Validação de codecs | `src/audio/validacao/` |
| Preferência e decisão vocal | `src/audio/vocais/` |
| Descoberta e inventário de ferramentas | `src/ferramentas/` |
| Node: runtime, cache e instalação | `src/ferramentas/node/` |
| yt-dlp: release, transporte e instalação | `src/ferramentas/ytdlp/` |
| FFmpeg: release, transporte, ZIP, instalação e validação | `src/ferramentas/ffmpeg/{release,transporte,zip,instalacao,validacao}/` |
| Layout e acesso a diretórios | `src/infraestrutura/` |
| Evidências e manifestos | `src/integridade/` |
| Permissões e elevação Windows | `src/plataforma/windows/` |
| Journal e recuperação de publicação | `src/publicacao/` |
| Consultas, candidatos e provas | `src/selecao/` |

`tests/` contém testes e fixtures; `docs/` contém documentação e auditorias. Documentos históricos preservam os caminhos da época; este mapa descreve a distribuição atual.

A reorganização preserva o principal, parâmetros e raiz de dados. CSV e caminhos relativos do usuário continuam relativos à pasta do principal; `-Destino` conserva seu significado. Executáveis e configurações não foram realocados.

`tests/estrutura_repositorio.tests.ps1` compara o código com a fonte Git anterior à reorganização (`73d2f04`), permitindo somente mudanças de caminhos de módulos, e confere sintaxe, inventário e imports canônicos. Git é usado apenas pelo teste.

Consulte [o registro de validação](reorganizacao-validacao.md) para os resultados e limites da suíte legada. Preservação estrutural não significa aprovação integral dos testes MP3 incompatíveis com a política AAC/AC3.
