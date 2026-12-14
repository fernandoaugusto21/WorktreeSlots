# Backlog

Registrado localmente até o projeto ter repositório próprio com issues.

## Abertas

- **I6 — slot livre com submódulo inicializado não converte:** depois de `git submodule update --init`
  dentro de um slot livre, `Convert-WtSlot.ps1 -Empty` falha com "working trees containing submodules
  cannot be moved or removed". O `git worktree remove` barra mesmo depois do `git submodule deinit`,
  porque o git também recusa enquanto existir `<gitdir comum>/worktrees/<slot>/modules`.
  **Reprodução (sandbox, repo `exemplo` com submódulo `libs/tema` no slot `g1`):** attach, detach,
  `submodule update --init` no slot, `Convert-WtSlot -Slot g1 -Empty`: falha; com `submodule deinit -f`
  antes, continua falhando. **Contorno manual:** `git submodule deinit -f libs/tema`, mover
  `<gitdir comum>/worktrees/g1/modules` para `<pool>/_backup/`, e converter o slot de novo: passa.
  Achado na preparação da operação da coluna Usuário; não corrigido (fora do escopo dela).
- **I7 — coluna Usuário lê a credencial inteira do helper:** `Invoke-WtCredentialFill` roda
  `git credential fill`, cuja saída traz a senha/token junto com o username. A chamada roda sem prompt
  (`GIT_TERMINAL_PROMPT=0`, `GCM_INTERACTIVE=never`, limite de 10 s), o segredo fica só numa variável
  local e ao painel vai só o username. Ainda assim, o segredo passa pela memória do motor a cada
  `Update-WtStatus`, attach, detach, convert ou move. Onde agentes de IA rodam o motor sob a regra "o agente
  não toca credencial", o painel dispara uma leitura indireta de segredo. **Contorno atual:**
  `"userLabel": ""`. **A avaliar:** (1) obter o username sem pedir o segredo:
  `credential.<url>.username` do git config, usuário embutido na URL do remote, listagem de contas
  do GCM sem token (verificar suporte), cache do motor só com o username; (2) se o fill continuar
  necessário, isolar o segredo do processo do motor (processo auxiliar que devolve só o username,
  SecretManagement/DPAPI); (3) documentar no README e na REFERENCIA que a coluna consulta o helper e
  quando usar `"userLabel": ""` (credencial única na máquina, agentes rodando o motor); (4) teste com
  helper falso no sandbox que devolve um marcador em `password=` e verifica que ele não aparece em
  painel, console, log ou erro. Prioridade média; não bloqueia o modo ref.

## Resolvidas
- **I1 — ignorados que viram não rastreados no detach:** movidos para `<pool>/_backup` (T6, T7).
- **I2 — bateria de testes completa:** `tests/Test-Pool.ps1`, 41 verificações cobrindo a validação
  manual da v3/v3.2, conferida por mutação.
- **I3 — código duplicado na documentação:** Apêndice A removido; `tools/wt/` é a fonte única.
- **I4 — exemplos neutros:** caminhos, tickets, prefixos, arquivos de configuração e ferramentas
  de desenvolvimento trocados por exemplos genéricos.
- **I5 — idioma e licença:** pt-BR, licença MIT.
