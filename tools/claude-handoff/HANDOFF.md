# Larp no notebook do Fabricio: passagem para o Claude Code (08/12/2026)

Este arquivo resume o trabalho feito numa conversa do claude.ai. Leia antes de continuar.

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
- **Esta branch (`handoff/claude-code`)** = a de cima + `808fe90` (Tracy com sampling, só para build de perfil) + `tools/claude-handoff/`.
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
