# Startup Node e auditoria Supervisor–Worker

Checkpoint de 2026-11-15. Escopo autorizado: concluir o startup Node neste consumidor com fallback pago especifico; auditar a integracao somente por leitura e abrir duas issues sanitizadas. Nao houve correcao, teste modificador ou versionamento em repositorio externo. A autorizacao nao abrange a FT geral de audio/RCF.

## Implementacao e evidencia de aceite local

`runtime_node.ps1` conecta os helpers ja existentes de metadados PE, release oficial, validacao e cache. `Resolve-ScriptTools` recebe opt-in `BootstrapNode`; o principal o ativa no Windows apos o preflight de escrita e usa o caminho validado em `--js-runtimes`. O teste de versao seguro nao e repetido pelo executor generico. Unix conserva o fluxo opcional anterior.

Os candidatos existentes sao bytes nao confiaveis ate coincidirem com manifesto oficial; metadados de versao nao autorizam execucao. O cache pertence a raiz de saida; ponteiro estrito e apenas pista e nao substitui verificacao. Cache ocupado e preservado, com uma alternativa limitada de recuperacao. Nao se altera PATH nem Node instalado no sistema. Rede oficial permanece necessaria inclusive para validar candidato existente; nao se afirma assinatura, funcionamento offline ou protecao absoluta contra toda corrida de filesystem.

Validacoes ja executadas, sem repeticao nesta retomada:

| Evidencia | Resultado e limite |
| --- | --- |
| `tests/runtime_node.tests.ps1` | PASS, 40 verificacoes; HTTP, metadados e invocador simulados; locks, hashes e I/O reais. Cobre candidato invalido, PATH alternativo, arquiteturas, manifesto compartilhado, instalacao/reuso, cache corrompido, recuperacao, ponteiros e contratos invalidos. |
| `tests/bootstrap_node_startup.tests.ps1` | PASS, cinco verificacoes; prefixo real do startup extraido por AST, preflight de escrita real, dependencias simuladas, caminho Node nos argumentos, antes de lote/estado. |
| Ensaio Node existente | PASS; descoberta Root/PATH real, PE/hash e `--version` reais no Node v22.21.0 X64. Manifesto canonico previamente obtido reproduzido por handler, uma consulta esperada, zero novos downloads/cache. Nao e novo teste de rede ao vivo. |
| Regressoes direcionadas | PASS: descoberta yt-dlp; inventario (59); integracao inventario/resolver; bootstrap FFmpeg (4); preflight (17). |

Recibo local do ensaio real: `tests/.runtime-node-startup-real-c04001e465c94cec9795ab8f8b3009e1/result.json` (ignorado). SHA-256 do executavel: `47cd67453da180a39cdf5daedb89862667b8e627e60c116607874633450cd30d`. Manifesto: `https://nodejs.org/dist/v22.21.0/SHASUMS256.txt`, SHA-256 `eb74ba9075522fdc377afcfda87c4360a52f6e8b4f5ffb9cb54eddf4524f68f5`. Esses bytes oficiais sao a expectativa independente; metadados ou resultado do proprio invocador nao bastam.

Nao houve novo download de audio, ensaio completo dos 372 itens, homologacao macOS, nova homologacao Linux ou aceite da FT geral. Testes de startup nao comprovam qualidade/procedencia musical nem disponibilidade remota.

## Auditoria causal aproveitada

A amostra principal foi uma unidade write pequena: fixture obrigatoria de 31 linhas, dois arquivos novos, `expect_changes` e teste exato autorizado. Houve 11 eventos de leitura, sem edicao/teste. A guarda orientou editar apos dois ciclos estagnados e interrompeu no quarto. Classificacao persistida: `WORKER_INCOMPLETE`, nao `WORKER_INFRA_ERROR`. A falha ocorreu na passagem de leitura para implementacao, nao demonstrou erro de filesystem ou impossibilidade de escrita.

Foram sete respostas, duas compactacoes e janela configurada de 32768. Contagens observadas de prompt: 7419, 10264, 12947, 9618, 12301, 9184, 11867. A soma 73600 nao representa ocupacao simultanea. O estimador conservador baseado em bytes JSON/2 ultrapassou o limiar e acionou compactacao (23333→16221 e 22525→16033); isso nao prova que compactacao causou o loop. Ferramentas e instrucoes de escrita constavam do pedido entregue. Nao houve chamada de recuperacao do contexto na amostra. Interacao entre recuperacao, compactacao e ledger de leituras permanece hipotese.

Nao havia OOM/timeout registrado na amostra; memoria livre observada era aproximadamente 12 GB. Isso nao exclui limitacao ambiental geral. `runtime.json` preserva runner/hashes, mas nao identidade/digest do modelo resolvido nem opcoes efetivas: lacuna de observabilidade confirmada. O modelo padrao de configuracao nao prova o modelo efetivamente usado.

Controle `command_sequence` conseguiu editar e validar na mesma instalacao; seu sucesso comprova esse caminho deterministico, sem atribuir cognicao a ele. Tentativas pertinentes anteriores reduziram escopo/leitura, separaram fonte/teste e forneceram evidencias sem ferramentas. Algumas respostas estruturadas eram formalmente validas mas semanticamente erradas; isso nao prova defeito de permissao. Parte das falhas deterministicas anteriores veio de script incorreto do Supervisor. Nao se atribui toda falha a integracao nem se recomenda remover a guarda. Um consumidor foi observado; nao houve reproducao externa.

Hashes da instalacao examinada, para rastreabilidade da auditoria:

- `worker-core.mjs`: `3eab1bd35c9d65b09cbcf5602aaded704dd9d200a8e16e499ce552c3075abe7c`.
- `context-manager.mjs`: `addcc0cf78334908092424403b930782430a2e411fafd79ae64ff3cd43433f6d`.
- `progress-guard.mjs`: `8d127ab9947545f79c435a06f0147ac6f813b195d417db93fdce1ac42a99b1bb`.

Resultados terminais e evidencias anteriores foram aproveitados; nao se repetiu `local_result`, inferencia local ou exploracao recuperavel nesta retomada. Nenhuma nova nota Q8S e atribuida a esta execucao direta do Supervisor.

## Governanca e encaminhamento realizados

Consultados o AGENTS de `JeanCarloEM/gpt-localworker` em main (blob `7c51a8f3c205a84006d62fb8e65f23508e33fbc3`), o AGENTS de `jcempro/agents.md` em dev (blob `d1eba0cc717920d8f193499ad94c1c58f8dd4f7d`) e os respectivos roteamentos pertinentes. `core.authority` §2.1 preserva a fronteira corrente; `upstream-sharing` §§2–4 exige encaminhamento sanitizado, rastreavel e autorizado. Cenario consultado: blob `bfe2b1223ab03bdcccf32249bb1fe6b798a56ca0`. Correspondencia Construtor/filhos e condicional e aditiva; nao e adocao automatica nem transferencia de autoridade. Abrir issue nao inicia FT nem autoriza sua implementacao.

Busca previa por equivalentes retornou vazia; indice de recusas retornou 404, sem inferir aprovacao. GET posterior a publicacao interrompida confirmou lista vazia, evitando duplicacao.

O usuario autorizou expressamente publicar as duas issues sanitizadas. A revisao automatica inicialmente rejeitou a publicacao tecnica apesar da aprovacao direta no chat; a tentativa de governanca chegou ao GitHub e falhou com `403 Resource not accessible by integration`. Apos novo pedido expresso para tentar novamente, a lista de issues foi reconciliada (vazia) e ambas foram criadas pelo mesmo conector GitHub, com recibos contendo numero, URL, corpo e estado aberto. Nao houve contorno por outro transporte. O sucesso posterior nao comprova a causa do bloqueio anterior.

Publicacoes confirmadas em 2026-11-15: [issue tecnica #1](https://github.com/JeanCarloEM/gpt-localworker/issues/1) e [issue de governanca #2](https://github.com/JeanCarloEM/gpt-localworker/issues/2). Textos locais preservados: [tecnica](issue-tecnica-localworker.md) e [governanca](issue-governanca-localworker.md). Nenhuma implementacao externa foi iniciada.

**Aceite cumulativo:** startup e auditoria local atendidos no escopo acima; ambas as publicacoes externas confirmadas. Encerrado este pedido delimitado, sem declarar concluida a FT geral de audio/RCF ou resolvidos os problemas encaminhados nas issues.
