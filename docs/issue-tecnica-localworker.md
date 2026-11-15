# Diagnostico de releituras sem implementacao e identidade efetiva ausente nos recibos

Publicado em 2026-11-15: [JeanCarloEM/gpt-localworker#1](https://github.com/JeanCarloEM/gpt-localworker/issues/1). Texto sanitizado. Criar a issue nao autoriza implementar sua correcao.

**Observado/esperado:** microtarefas write em consumidor Windows/PowerShell, com alvos explicitos, expect_changes e teste exato, terminaram em releituras sem edicao. command_sequence escreveu e validou na mesma instalacao. A guarda de estagnacao encerrou o loop conforme implementado; nao se propoe desativa-la.

**Deficiencia comprovada:** o runtime.json examinado registra runner/hashes, mas nao identidade/digest do modelo resolvido nem opcoes efetivas. Essa lacuna impede separar causalmente capacidade do modelo, contexto e integracao. Houve compactacao numa unidade pequena: estimador acima do limiar e contagens observadas de prompt abaixo da janela. Relacao causal com releituras e hipotese.

**Condicoes/tentativas:** fixture curta, dois arquivos novos e teste autorizado. Ja se reduziram escopo/leitura, separaram fonte/testes e forneceram evidencias sem ferramentas. Comparar inferencia com controle command_sequence. Sem OOM/timeout registrado na amostra; isso nao exclui limitacoes ambientais gerais. Parte das falhas deterministicas anteriores era erro do Supervisor, nao do Worker. Versao de worker-core.mjs examinada: SHA-256 `3eab1bd35c9d65b09cbcf5602aaded704dd9d200a8e16e499ce552c3075abe7c`.

**Abrangencia/aceite:** um consumidor observado; lacuna de instrumentacao compartilhada, sem alegar falha universal. Registrar modelo/digest/opcoes efetivos sanitizados; correlacionar compactacao, evidencias ativas e recuperacao; reproduzir edicao+teste ou impedimento causal acionavel. Preservar guardas, contratos, recursos e isolamento. Busca previa de issues retornou vazia.

Sem credenciais, caminhos privados, IDs de jobs ou configuracao individual.
