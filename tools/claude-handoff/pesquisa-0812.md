# Pesquisa de forks e ports novos (08/12/2026, tarde)

- Fonte: portwatch-vi.xyz `data/tracker.json`, atualizado 08/12 16:20 UTC.
  - 80 repositórios novos foram vistos pelo "scout" em 08/12.
  - Clonei e li 49 deles: os novos com cara de port e os candidatos ativos.
- Ficaram de fora:
  - ferramentas, mod menus, launchers, Android, macOS e navegador;
  - cópias de repositórios removidos por DMCA (xcl-ultimate e test1 são cópias do XCL; mandy-copy).

## Baseados no larp
- **MiniXS (Androtim/MiniVI)**: v2.1.0-rc.3 a rc.5 em 08/12.
  - Mudanças: governador dinâmico de VRAM (`LARP_DYNAMIC_VRAM`), orçamento de streaming pela resolução e pelo orçamento DXGI, "scheduler de 6 núcleos".
  - Tudo vem em lotes gigantes, sem FPS medido. Não portado.
- **SlaktarnVI**: Linux/AMD; o commit de 08/12 é só o merge da v1.2.5 (que já temos).
- **HappyNvidia**: 2 commits (teclado/mouse, 720p). Nada.
- **LeoTux**: Linux/Proton (RX 7800 XT, 36,6 FPS). Nada para Windows/NVIDIA.

## Baseados no VIctory (outra arquitetura; ideias, não código)
- **butucas-build** (RTX 4070S, 60 FPS Series S): build com **PGO** (profile-guided optimization) e `-Ctarget-cpu=x86-64-v3`.
  - Medição deles: p50 de 21,6 para 19,0 ms com PGO e outras mudanças juntas.
  - Lição: o próprio jogo, sem nenhum draw da camada, custa ~15 ms por quadro num 9800X3D.
  - A maior troca isolada deles foi `LOD_SCALE=0.5`; nós já usamos `object_detail_distance` 0.35.
  - → **Implementado**: feature `pgo` + `scripts/pgo.sh` no larp, e build x86-64-v3.
- **victory-low-end** (i7-4790 4C/8T, RX 7600): CPU fraca.
  - Ideias: XMA e Opus em threads próprias, reverb com menos CPU, prioridade das threads do jogo limitada, menos VRAM em buffers de 64 KiB.
  - O larp v1.2.6 trouxe `LARP_DSP_REVERB=0` → teste `v126semreverb`.
- **foxhound-Kestrel** (RTX 5070): +27% de FPS cortando a submissão, −2,2 GB de VRAM separando as texturas pequenas.
  - O larp já põe as texturas pequenas em heaps próprios (`texheap.rs`, placement de 4 KiB).
  - As mudanças de submissão são da arquitetura do VIctory.
- **KovaGTA6**: tira o EcoQoS do Windows 11. O larp já faz isso (`runtime.rs`, ProcessPowerThrottling).
- **kestrel-next**: mimalloc v3 (o larp já usa) e otimizações para Ryzen dual-CCD (não se aplica).
- **Lockhart-Nvidia** (alvo: 3060 Laptop 6 GB): ainda sem números.
- **Project-Radhan**, **VIctory-MA**, **PROJECT_ALPHA**, **ApexVI** e outros: nada novo medido que sirva.

## Implementado na branch `perf/6gb-16gb-v126` (fork fabb007)
1. `larp-v1.2.6-perf.exe` agora compilado com `-Ctarget-cpu=x86-64-v3` (AVX2/FMA/BMI; o i5-13420H tem).
2. PGO:
   - `larp-pgo-treino.exe` (instrumentado, mais lento) + teste `pgotreino`, que grava `pgo\larp-<pid>.profraw` a cada 20 s.
   - Depois disso eu junto os perfis (llvm-profdata) e gero `larp-v1.2.6-pgo.exe` (teste `pgo`).
3. Testes no `launch.ps1`: `v126`, `v126semreverb`, `semreverb`, `pgotreino`, `pgo`.
