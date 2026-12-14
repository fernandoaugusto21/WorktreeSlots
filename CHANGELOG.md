# Changelog

## [Não lançado]

## [0.2.0] — 2026-12-14

Primeira release publicada. Inclui tudo da 0.1.0, que não chegou a ser publicada (seção [0.1.0] do `CHANGELOG.md`).

### Atualizando de v3.2 (scripts copiados à mão ou gerados do antigo Apêndice A)

1. Espere não haver operação em curso no pool. O lock é o handle aberto, não a existência de `<pool>/.lock`.
2. **Crie o `wt.config.json` antes de trocar os scripts**, levando para ele o que estava editado no bloco
   CONFIGURAÇÃO GLOBAL do `WtCommon.ps1` (pool, perfis, faixas, rótulos). Chave desconhecida é erro.
3. Faça backup da pasta de scripts e copie por cima só os `*.ps1` de `tools/wt/`. Mantenha os seus
   `profiles/`; não copie `profiles/exemplo.ps1`.
4. Rode `Update-WtStatus.ps1 -NoFetch`: o console termina com `(motor 0.2.0)` e o painel diz
   "pelo motor 0.2.0".

Quebras em relação ao v3.2:
- A configuração sai do `WtCommon.ps1` e vai para o `wt.config.json` (ou `WT_CONFIG`).
- A referência não traz mais o código (Apêndice A). **Cópias antigas da referência, e skills que mandam gerar os
  scripts a partir dela, estão obsoletas:** atualize o passo 0 das skills (seção 8 da referência), que agora manda
  parar e avisar.
- Um slot detached com ref registrada (`-Ref`) conta como ocupado.
- Os perfis `<repo>.ps1` do v3.2 continuam valendo sem mudança.

### Mudanças

- **Mudado — coluna Usuário desligada por padrão:** o padrão de `userLabel` passa a ser `""`. A coluna consulta
  o helper com `git credential fill`, que devolve também o segredo, e com o padrão antigo essa consulta rodava já
  no primeiro `Update-WtStatus` de uma instalação sem `wt.config.json`. Para ligar: `"userLabel": "Usuário"`.
- **Novo — versão do motor:** `$script:WtEngineVersion` no `WtCommon.ps1`, mostrada no cabeçalho do painel
  ("pelo motor 0.2.0") e no fim do `Update-WtStatus` (`(motor 0.2.0)`).
- **Novo — release empacotada:** `build/New-WtPackage.ps1` monta `WorktreeSlots-<versão>.zip` (pasta raiz de nome
  fixo `WorktreeSlots-<versão>/`), `SHA256SUMS.txt` e as notas tiradas desta seção. O CI (`.github/workflows/ci.yml`)
  roda as cinco baterias em `windows-latest` a cada PR e push em `main`, e publica a release no push de uma tag
  `v<versão>` igual à `WtEngineVersion`.
- **Testes — resultado legível por máquina:** cada bateria termina com `RESUMO Test-<nome>: N OK, M FALHOU` e sai
  com código 1 quando algo falha ou nada foi verificado; a saída dos pwsh filhos é lida como UTF-8, qualquer que
  seja o console de quem dispara (antes, um Git Bash dava falso `FALHOU`).
- **Docs:** o passo 0 do modelo de skill `wt-attach` manda parar e avisar quando os scripts faltam, em vez de
  copiá-los ou gerá-los.
- Testes: `tests/Test-Config.ps1` ganha C10 (versão no painel e no console); C7 passa a conferir a coluna
  desligada no padrão; `tests/Test-User.ps1` liga a coluna no próprio config.
- **Novo — modo ref no attach:** `Attach-WtSlot.ps1 -Ref <ref> -Kind <faixa> -Ticket <id> -Purpose "..."`
  ocupa um slot com checkout *detached* de uma ref (remota, sha ou commit de merge de uma PR), para
  validar algo sobre ela sem worktree avulsa nem checkout principal. A branch local da ref nunca é tocada.
  A faixa vem do tipo da operação (`-Kind` = `label` de uma regra da política), não do nome da ref.
  O registro guarda `ref`, `refSha` e `kind`, e o slot conta como **ocupado**: antes, um slot detached e
  limpo aparecia livre e podia ser tomado pelo attach seguinte. Painel e console mostram a ref com o sha
  curto e avisam se o HEAD saiu dela. `Detach -Slot` libera com o fluxo normal (harvest incluído);
  `Move` respeita a faixa do `kind`; os ganchos recebem `Ref`, `RefSha` e `Kind`.
- Testes: `tests/Test-Ref.ps1` (R1–R9, 29 verificações).

- **Novo — coluna Usuário no painel:** mostra a conta da credencial que o `git push` de cada slot vai
  usar (o `username` do helper; o usuário de uma URL ssh; `_(local)_` para remoto local). Fica logo
  depois de Repo nas duas tabelas. O cabeçalho vem de `userLabel` em `wt.config.json` (desligada por
  padrão: veja "coluna Usuário desligada por padrão", acima). Só o username é exibido: nunca e-mail, `user.name` nem a senha do helper.
  Uma consulta ao helper por (repo, URL) por painel.
- **Corrigido — painel desatualizado no `Convert` sem efeito:** `Convert-WtSlot` com o slot já livre
  no repo pedido, ou já vazio com `-Empty`, saía sem regerar o painel. Um painel escrito por outra versão
  do motor (por exemplo, sem a coluna Usuário) continuava assim. Agora regera também nesses casos.
- **Novo — coluna Usuário no console:** a tabela que o `Update-WtStatus` imprime ganha a coluna (texto
  puro: `alice`, `(local)`), logo depois de Repo, e some com `userLabel` vazio. Console e painel
  compartilham o cache: continua uma consulta ao helper por (repo, URL).
- Testes: `tests/Test-User.ps1` (U0–U24, 25 verificações; U18–U24 cobrem a coluna depois de cada
  operação e no console); `tests/Test-Config.ps1` ganha C7–C9
  (padrão, `userLabel` custom e vazio).

## [0.1.0] — não publicada (incluída na 0.2.0)
Primeira versão como projeto: os scripts deixam de "nascer" do Apêndice A da referência e passam a
viver em `tools/wt/`.

- Base: o engenho v3.2 (pool compartilhado entre repositórios, perfis por repo, lock, estado
  `vazio`, conversão de afinidade, *harvest*, `-Stash`, faixas de slot por tipo de branch, `Move`).
- **Corrigido — detach com submódulo:** uma branch que adicionou um submódulo e o inicializou no
  slot deixava a working tree dele como pasta não rastreada depois do detach (o `git switch` não a
  remove), e o slot ficava "sujo". Agora o detach:
  - recusa antes de qualquer efeito se o submódulo tiver alterações ou HEAD não publicado;
  - move a working tree do submódulo órfão para `<pool>/_backup/<slot>_<data>/`, com
    `RESTAURAR.txt` (nada é apagado);
  - alinha com `git submodule update` o submódulo que existe na base em outro commit;
  - avisa se o slot continuar sujo.
- **Novo — `wt.config.json`:** configuração por instalação (pool, perfis, faixas, nomes de slot,
  rótulos) num JSON ao lado dos scripts ou apontado por `WT_CONFIG`, sem editar `WtCommon.ps1`.
  Caminhos relativos à pasta do JSON; chave desconhecida é erro.
- **Novo — `ticketLabel`:** o cabeçalho da coluna do id extraído da branch é configurável.
- **Corrigido — ignorados que viravam não rastreados:** arquivos ignorados por um `.gitignore` que
  só existe na branch deixavam o slot sujo depois do detach. Agora vão para o mesmo
  `<pool>/_backup/<slot>_<data>/`; o que é ignorado também na base fica no slot.
- **Docs:** `docs/REFERENCIA.md` deixa de trazer o código (o antigo Apêndice A); `tools/wt/` é a
  fonte única. A validação manual da v3/v3.2 está preservada no README. Exemplos neutros (caminhos,
  tickets, prefixos, arquivos de configuração).
- Licença MIT.
- Testes: `tests/Test-Detach.ps1` (T1–T7), `tests/Test-Config.ps1` (C1–C6) e `tests/Test-Pool.ps1` (P1–P26, 41 verificações).
