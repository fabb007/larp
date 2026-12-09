# Larp no notebook do Fabricio: passagem para o Claude Code (atualizado 08/12/2026, 20h)

Este arquivo resume o trabalho feito numa conversa do claude.ai. Leia antes de continuar, e leia também:
- `v126.md`: a build nova sobre a v1.2.6-rc.2;
- `pesquisa-0812.md`: os forks novos e a PGO.

## 09/12, 05h: branch sobre a v1.3.0 (o mais recente; Cowork; ver diario\2026-12-09.md)
- **Branch principal agora: `perf/6gb-16gb-v130`** = larp v1.3.0 + os nossos commits + #3145 (otimizador de DXIL; `WIDE`/`DOM_LOADS` só com `LARP_SHADER_OPT=511`) + #2335 (contadores do RT na VRAM; `LARP_RT_COUNTS=host` volta ao antigo).
- O Fabricio **liberou o código do OceanDrive e do VIctory** (só o que está publicado em repositórios no ar).
- O crash da v126b: o shader heap da NVIDIA é **por nome de exe**. Rodar `nv-profile-testes.cmd` como Administrador antes de qualquer teste com exe de outro nome.
- Exe `bin\larp-v1.3.0-perf.exe`; testes `v130`, `shaderopt`, `hostfloat`, `rtcpu`.
- Plano e pesquisa: Projeto `larp-plano-0912.md` (seções 6 a 10: clancy, JustCity, VODKA).
- Pendente: compilar no Windows, com DXC de verdade, os shaders de substituição extras do VODKA (29 a mais que o larp), para um teste com `LARP_SHADER_REPLACE=<pasta>`.

## 09/12, 00h40: v126b, umafila, semskip (Claude Code; ver diario\2026-12-09.md)
- **v126b: 12,3 FPS (empate com o v1.2.4), mas a partida caiu com device removed (0x887A0005) depois de ~7 min. Não promover.** Repetir com `LARP_D3D12_DRED=1`.
- `umafila` 12,8 (+0,7, ganho pequeno), `semskip` 12,6 (empate). Referência: `boost`/`cardtimes` ~12,1.
- CI do fork: `host::meter_tests::a_debug_second_leaves_the_host_uncreated` falha na branch v126.

## 08/12, 23h: testes de GPU e contador de PSO (Claude Code; detalhes no diário)
- **Referência mudou:** os 15 FPS de 07/12 eram com `crowd_density=50%` e `traffic_density=50%`. Com multidão e trânsito no padrão, o `larp.exe` dá **~12 FPS reais**, e a GPU fica em 99-100%. Hoje o limite é a placa.
- `ultraperf` deu +2 FPS e `semnis` +1, ambos com poucas amostras. `v126` e `v126semreverb` empatam com o v1.2.4.
- Faltam `series-s` (de hoje), `v126b` (aquecer antes), `umafila` e `semskip`.
- Contador de PSO: ~3,4 mil trocas reais por quadro, 5,2 mil puladas (`kept`) e **~0 desnecessárias** ("same after" 0,1/quadro). Cortar SetPipelineState redundante não rende nada; o alvo de CPU é `stage_lists` no `bind`.
- Ferramenta de análise: `tools/claude-handoff/tracy-critexp/` (exporta zonas, trocas de contexto, plots e zonas da placa).

## 08/12, 20h: upstream main na v126 (o mais recente)
- `perf/6gb-16gb-v126` agora = v1.2.6-rc.2 + os nossos commits + **merge de larpcity main** de 08/12 (#3986, #3951, #2586, #2206, #3251, #3901, #3565, #3864) + `bc926c2` (italiano das chaves dos sliders, para o teste de i18n).
- Merge sem conflitos de texto. O port do #424 (`quick_keeping`/`take_quicked`) segue o mesmo protocolo de entrada da varredura nova do #3986.
- **Primeira partida da v126b traduz todos os shaders de novo** (o #2586 e o #3251 mudam `larp-shader/src/emit/lower.rs`) e refaz os blobs de samplers estáticos (#2206). A v126 (rc.2) também recompilava, comparada ao `larp.exe` (a v124-perf2 tinha o #484 no tradutor). Para A/B: aquecer uma partida antes de medir.
- Exes em `bin\`:
  - `larp-v1.2.6-perf2.exe` (teste `v126b`);
  - `larp-tracy.exe` + `larp.pdb`: esta branch + `Claude outputs\larp-v1.2.6-pso-stats.patch`, branch `prof/v126b-pso-stats`;
  - os anteriores: `larp-tracy-v126rc2.exe`/`.pdb`.
- Testes novos (exe padrão): `umafila` (`LARP_ONE_QUEUE=1`), `semskip` (`LARP_OPT_SKIP_UNTOUCHED_LISTS=0`). O Claude Code já tinha posto `ultraperf`, `semnis`, `boost` e `cardtimes`.
- Diário do dia: `Claude outputs\diario\2026-12-08.md`.
- Testes Linux que passam: larp-core, larp-game, larp-shader, larp-formats, larp-pe, larp-pipeline. larp-gpu, larp-hle e larp só compilam aqui.
- PDBs grandes (>25 MB) não passam pelo `device_commit_files` com `stagedPath`: mandar com SendUserFile e usar o `fileUuid`.

## O que mudou em 08/12 (tarde)
- **Branch principal agora: `perf/6gb-16gb-v126`** (esta branch).
  - Base: larp **v1.2.6-rc.2** + 11 commits nossos portados da v124-perf2 + correções do rebase + feature `pgo` (`scripts/pgo.sh`).
  - Os PRs #1557, #1230, #590, #2389, #2378, #1774 e #655 já vêm da v1.2.5. O #484 saiu (revertido no upstream).
- **Build cruzada no Linux**: precisa de `--target x86_64-pc-windows-msvc` explícito; sem ele os RUSTFLAGS vazam para o host.
  - `RUSTFLAGS="-Ctarget-cpu=x86-64-v3" cargo xwin build --release --locked -p larp --target x86_64-pc-windows-msvc`
  - No Windows: `cargo build --release --locked -p larp`, com `RUSTFLAGS=-Ctarget-cpu=x86-64-v3`.
- **Exes novos em `bin\`**, ao lado do `larp.exe` (que continua sendo o v1.2.4 + 19, a branch `perf/6gb-16gb-v124-2`):
  - `larp-v1.2.6-perf.exe`: v126 + x86-64-v3;
  - `larp-pgo-treino.exe`: instrumentado para PGO.
- **Testes novos no `launch.ps1`**: `v126`, `v126semreverb` (`LARP_DSP_REVERB=0`), `semreverb`, `pgotreino`, `pgo`.
- **Nada disso foi testado no jogo ainda.** Ordem combinada, no mesmo lugar do mapa:
  1. `series-s.cmd`
  2. `teste-v126.cmd`
  3. `teste-v126semreverb.cmd`
  4. `teste-pgotreino.cmd` (10 min variados; grava `pgo\larp-<pid>.profraw` a cada 20 s)
  5. Depois: `PGO=... scripts/pgo.sh use` com os .profraw em `$PGO/raw` gera o exe final, que vai para `bin\larp-v1.2.6-pgo.exe` (teste `pgo`).
- Para comparar os logs (`logs\play-<teste>.log`): linhas `host: N fps, X ms/frame (Y ms preparing … D draws/frame … about G% busy`. Use só os trechos de gameplay (>3000 draws). Referência: ~14-15 FPS reais em tudo até agora.
- O teste `free` (`LARP_CORES=free`) não ganhou nada (14,1 contra 14,7). O teto de ~15 FPS parece ser trabalho serial por quadro: muito dele é o próprio jogo.

---
## Histórico (07/12)
## Objetivo
- Jogar o larp (recompilação do GTA VI de Series S para PC) a **30 FPS até o Natal de 2026**.
- Notebook: Acer Nitro V15, i5-13420H (4 P-cores + 4 E-cores, 12 threads), 16 GB de RAM, RTX 3050 6 GB (orçamento DXGI de 5233 MB).
- Instalação: `C:\Games\Larp cfn`, rodando como Series S (`series-s.cmd`).
- Situação hoje: **~15 FPS reais e ~30 na tela** com geração de quadros DLSS 2x (Streamline + MFG Unlocker).

## Repositório
- Upstream: `larpcity/larp` (remote `origin` aqui aponta para `gamingwithhomie/larp`). Fork do usuário: `fabb007/larp`.
- Build (cruzado do Linux): `cargo xwin build --release -p larp`
  - Variáveis: `DXC=<dxc falso ou real>`, `CL=-D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH`, `XWIN_ACCEPT_LICENSE=1`.
  - No Windows: `cargo build --release -p larp`.
- **Branch instalada (`bin\larp.exe`): `perf/6gb-16gb-v124-2`** (local `v124-perf2`, 8a34db8). É a v1.2.4 + 8 commits (`perf/6gb-16gb-v124`) e mais estes:
  - PRs portados: #1557, #1230, #484 (com correção do perf_flags), #590, #2389, #2378, #1774, #655;
  - `19464d0` `LARP_RECORD_PRIORITY`: threads de gravação na prioridade dos workers do jogo (`off` desliga);
  - `01cefff` `RUST_HEAP_DEDUP=1`: dedup de uploads grandes de heap (larp-amd #248), opt-in;
  - `8a34db8` pager: categorias do streaming mantidas inteiras quando cabem (`LARP_STREAM_SCALE_ALL=1` volta ao antigo).
- A branch `handoff/claude-code` (07/12) = v124-perf2 + `808fe90` (Tracy com sampling, só para build de perfil). Para perfilar na v126, aplicar esse commit (as features no `crates/larp-tracy/Cargo.toml`).
- PRs pequenos prontos no fork: `pr/low-ram-pipeline-wait` (089ea84), `pr/rt-off-fg-guard` (c6e8ac4).
  - O PR #2816 foi fechado em 07/12 com um plano: dividir, provar com medições e abandonar o RT off.

## Arquivos em `tools/claude-handoff/`
- `launch.ps1`: cópia do `bin\launch.ps1` instalado, com env vars e testes A/B (`-Test base|espera0|rtoff|piso1990|fsrfg|dlssfg|fg2|fg3|mvfg|semprio|dedup|tracy|free`). Cada `teste-X.cmd` chama `launch.ps1 -SeriesS -Test X`. O log fica em `logs\play-X.log`.
- `settings.ini`: as configurações boas (`data\7952987A\settings.ini`), com:
  - DLSS desempenho (render 960x544 → 1080p), frame_generation=2x dlss, reflex on;
  - texturas 2 níveis abaixo, object_detail_distance 0.35;
  - **multidão e trânsito no padrão** (o usuário não quer reduzir).
  - Não use as configurações "leves" (sombras e GI em low): deixam a imagem lavada, sem sombras.
- `tracy-sampexp/`: ferramenta própria (sobre o Tracy 0.14.1, em `src/sampexp`). Lê um `.tracy` e escreve linhas `T` (threads), `S tid tempo endereços…` (amostras) e `Z tid início fim nome` (zonas).

## Perfil (Tracy, `logs\perfil.tracy`, 30 s, 407 quadros)
- **Divisão da CPU**:
  - código do jogo: 50%;
  - larp: 20,6%;
  - driver NVIDIA: 8%;
  - kernel: 4%.
- **Threads**:
  - 5 workers do jogo perto de 100%;
  - threads de gravação: larp 44%, jogo 24%, driver 21%.
- **Pontos quentes do larp**:
  - `draw::State::bind`: 11,9% inclusivo, sendo 58% disso `stage_lists` → `list_entry_read`;
  - `execute_indirect`: 9,2%;
  - `prepare_with`: 6,8%;
  - `larp_read_in_place_at`: 2%.
- **Fases do jogo, por quadro**:
  - phase 1 "lighting": ~31 ms, numa thread só;
  - cena/água: 13 ms (larp 47%, driver 27%);
  - sombras em cascata: 8,4 ms;
  - g-buffer: 8 ms (larp 56–62%).
- Símbolos: llvm-symbolizer com `larp.pdb`. Base do exe na captura: 0x7ff7e18e0000; módulo do jogo: 0x7ffd87f70000.

## Testes (FPS real nos trechos de gameplay, >3000 draws)
| teste | FPS | GPU "busy" |
|---|---|---|
| base (sem FG) | 15,0 | 94% |
| rtoff | 14,9 | 89% |
| fg3 (setup atual) | 14,7 | 96% |
| free (`LARP_CORES=free`) | 14,1 | 97% |

**Conclusão:** tudo fica parado em ~15 FPS reais.
- Soltar o jogo nos E-cores não ajuda.
- Desligar o RT alivia a GPU e não sobe o FPS.
- Hipótese: uma dependência serial por quadro, provavelmente a phase 1 "lighting" (~31 ms numa thread) ou uma espera entre gravação e submissão.

## Próximo passo
1. Montar o caminho crítico de cada quadro no Tracy: qual thread segura o quadro e quem espera quem (zonas `Z` + amostras `S` + context switches).
2. Depois, atacar o que segura o quadro. Se for o larp: o caminho `bind`/`stage_lists`.
3. Depois:
   - teste em missão para o streaming (#2346);
   - testes `dedup` e `mvfg`;
   - opcional: relatar ao larp o bug de 936p com DLSS-G (contornos RGB).

## Regras combinadas com o usuário
- Ele fala português. Explicar de forma simples e mostrar o texto antes de postar no GitHub, exceto quando ele mandar postar.
- Não reduzir multidão nem trânsito.
- Não ler nem copiar código do port "Ocean Drive" (retirado por DMCA).
- Geração de quadros: `LARP_MFG_UNLOCKER=1`; manter 1920x1080 (936p dá contornos coloridos).
- Para conferir a FG: `bin\RTXMFG-Universal.status.json` (`actualFramesPresented=2`).
