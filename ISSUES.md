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

### Atrito de adoção (I8–I26)
Itens levantados em 14/12/2026 ao atualizar para o `1fff285` uma instalação que rodava o v3.2 copiado à mão: 3 repos,
7 slots, Windows 10, PowerShell 7. A adoção deu certo (83/83 em sandbox; o painel real ficou idêntico, exceto o
horário). Prioridade: **A** = risco de erro silencioso, **B** = custo ou retrabalho, **C** = conforto. Ordem sugerida:
I8 + I9 → I15 + I22 → I18 + I20 → I16 + I17 + I12.

**Testes**
- **I8 (A) — teste com falha sai com código 0:** os `tests/Test-*.ps1` terminam com exit 0 mesmo com `FALHOU` ou
  `ABORT`; quem roda em lote ou por agente só sabe lendo a tabela. Proposta: `exit 1` quando houver `Ok -ne 'OK'`.
- **I9 (A) — sem linha de resumo:** contar exige regex sobre a tabela, e um grep por `FALHA|ERRO` dá falso positivo
  em descrições de casos OK ("lista por vírgula: erro, registro intacto"). Proposta: última linha fixa e parseável,
  `RESUMO Test-Pool: 41 OK, 0 FALHOU`.
- **I10 (B) — duração:** Pool 933 s, User 514 s, Detach 225 s, Config 59 s (~29 min); uma rodada perdida por
  reinício do IDE no meio. Proposta: modo rápido (`-Quick` ou subconjunto), rodar as baterias em paralelo, ou ao menos
  documentar o tempo esperado no README.
- **I11 (B) — resultado só no fim:** os `Check` só aparecem na tabela final; uma rodada interrompida não deixa nada.
  Proposta: imprimir cada verificação ao avaliá-la, mantendo a tabela no fim.
- **I12 (B) — sem runner:** cada bateria exige um `-Sandbox` novo e recusa um existente; rodada interrompida deixa
  pasta órfã. Proposta: `tests/Test-All.ps1 -Engine <dir> [-Sandbox <raiz>]`, com subpastas datadas, resumo
  consolidado, exit propagado e limpeza do sandbox quando tudo passa (`-Keep` mantém).
- **I13 (C) — ruído de CRLF:** com `core.autocrlf=true` global, o log começa com `LF will be replaced by CRLF`.
  Proposta: `core.autocrlf=false` nos repos do sandbox.
- **I14 (C) — helpers de credencial no `Test-User`:** a bateria configura `credential.helper` sintéticos; um hook de
  agente que bloqueie comandos com "credential" pode negá-la. Proposta: dizer no README que os helpers são falsos e
  só existem no sandbox, e permitir pular a bateria (`-SkipUser`).
- **I26 (B) — falso `FALHOU` com console fora de UTF-8:** disparadas de um shell cujo console não está em UTF-8 (ex.:
  Git Bash), as baterias decodificam errado as mensagens acentuadas do pwsh filho e falham em P1, P15, P19 e P23b,
  com o motor correto. Proposta: as baterias fixarem `[Console]::OutputEncoding` em UTF-8 no início e lerem a saída
  do filho como UTF-8.

**Instalação e atualização**
- **I15 (A) — ordem obrigatória não documentada:** se os scripts novos rodarem antes de existir o `wt.config.json`,
  o `userLabel` padrão faz o `Update-WtStatus` chamar `git credential fill` já na primeira execução (ver I7).
  Proposta: coluna desligada até alguém configurar `userLabel`, ou no mínimo um aviso destacado no README e no
  CHANGELOG ("crie o `wt.config.json` antes de trocar os scripts").
- **I16 (B) — sem instalador:** a troca foi manual (backup, copiar os scripts, conferir hashes, não copiar
  `profiles/exemplo.ps1`, criar o config, segurar o lock). Proposta: `Install-WtEngine.ps1 -From <tools/wt> -To
  <pasta>` que respeita o lock, faz backup datado, copia só os arquivos do motor, nunca sobrescreve `profiles/` nem
  `wt.config.json`, confere SHA-256 e grava a origem/versão.
- **I17 (B) — sem release nem tag:** a adoção teve de fixar por commit, e o "Não lançado" do CHANGELOG não diz o que
  muda para quem vem do v3.2. Proposta: tag/release (ex.: `0.2.0`) e uma seção "Atualizando de v3.2" com passos e
  quebras (config fora do `WtCommon.ps1`, Apêndice A removido, coluna nova no painel).
- **I18 (B) — sem versão legível por máquina:** só comentários "v3.2" ou comparação de hash dizem o que está
  instalado. Proposta: `$script:WtEngineVersion` (versão + commit) no `WtCommon.ps1`, mostrada no cabeçalho do painel
  e no console.
- **I19 (B) — validar o `wt.config.json` exige rodar o motor:** hoje só com dot-source do `WtCommon.ps1` e
  `WT_CONFIG` apontando para o candidato. Proposta: `Test-WtConfig.ps1 [-Path]` (ou `Update-WtStatus -ShowConfig`),
  que imprime a configuração efetiva sem fetch e sem gravar nada.
- **I20 (B) — comparar motores sobrescreve o painel vivo:** o `Update-WtStatus` grava o painel real e faz fetch de
  todos os repos. Proposta: `Update-WtStatus -PanelPath <arquivo> [-NoFetch]` (ou `-DryRun`), para validar o motor
  novo contra o pool real antes da troca.
- **I21 (C) — `.lock` permanente confunde:** o lock é o handle `FileShare.None`, não a existência do arquivo; um
  roteiro que dizia "sem `.lock`" quase gerou um falso bloqueio. Proposta: explicar na seção do lock da REFERENCIA e
  oferecer uma checagem (`Test-WtLock` ou `Update-WtStatus -CheckLock`) que responde livre/ocupado na hora.

**Documentação usada por agentes**
- **I22 (A) — cópias antigas da referência regeram o motor antigo:** referências da época do Apêndice A traziam
  skills com "gerar os scripts a partir do Apêndice A" se faltassem; depois da troca do motor, isso reinstalaria o
  código antigo em silêncio. Proposta: o passo 0 dos modelos de skill (REFERENCIA, seção 8) manda parar e avisar, e
  o CHANGELOG avisa que cópias com Apêndice A estão obsoletas.
- **I23 (B) — parte neutra e parte do agente no mesmo arquivo:** instalações com outro agente mantêm uma cópia
  adaptada da referência (3.6 e 8) e precisam portar à mão as seções 1–7 a cada versão. Proposta: separar modelo,
  algoritmos, config e armadilhas da parte específica do agente.
- **I24 (C) — seção 2.6 usa os nomes internos:** fala em `$WtSlotPolicy`/`$WtSlotPolicyStrict`, enquanto a seção 5
  manda configurar `slotPolicy`/`slotPolicyStrict` no JSON. Proposta: usar as chaves do JSON e citar a variável só
  entre parênteses.
- **I25 (C) — pasta do tarball:** o tarball do `gh api` extrai para `<dono>-<repo>-<sha7>/`, nome que os roteiros
  precisam descobrir. Proposta: documentar no README, ou fazer o instalador (I16) aceitar o tarball direto.

**O que funcionou bem na adoção (manter):** perfis antigos sem nenhuma mudança; padrões do motor iguais aos da
instalação, só a política de faixas e o `userLabel` foram para o JSON; chave desconhecida no JSON é erro; toda
consulta ao helper fica atrás de `userLabel`; as baterias recusam sandbox existente e não tocam nada fora dele.

## Resolvidas
- **I1 — ignorados que viram não rastreados no detach:** movidos para `<pool>/_backup` (T6, T7).
- **I2 — bateria de testes completa:** `tests/Test-Pool.ps1`, 41 verificações cobrindo a validação
  manual da v3/v3.2, conferida por mutação.
- **I3 — código duplicado na documentação:** Apêndice A removido; `tools/wt/` é a fonte única.
- **I4 — exemplos neutros:** caminhos, tickets, prefixos, arquivos de configuração e ferramentas
  de desenvolvimento trocados por exemplos genéricos.
- **I5 — idioma e licença:** pt-BR, licença MIT.
