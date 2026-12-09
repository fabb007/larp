# Larp: revisão de 09/12 e plano para parar de andar em círculos

## 1. Onde estamos (dados de 08-09/12, Claude Code)
- Com multidão e trânsito no padrão: **~12 FPS reais**, GPU a 99-100% em todos os testes. **Hoje o limite é a placa.** Os 15 FPS de 07/12 eram com densidade em 50%.
- Ganhos medidos e já aplicados em 09/12:
  - água, reflexos, partículas e volumétricos em low;
  - VRS;
  - sem nitidez (NIS);
  - DLSS em 42%;
  - `LARP_ONE_QUEUE=1`.
- Sem ganho: núcleos livres, prioridade, reverb, contador de PSO (trocas desnecessárias ≈ 0), v126/v126b (empate).
- A v126b caiu duas vezes com device removed (0x887A0005). O DRED aponta o shader heap da NVIDIA (512 MiB). O `nv-profile` ainda não pegou.
- **ultraperf** (64% menos pixels) deu só +2 FPS: **a maior parte do tempo da placa não depende da resolução.** É sombra, geometria (5-7 mil draws), compute, RT e o custo dos próprios shaders traduzidos.

## 2. Por que andamos em círculos
1. **Ruído maior que o efeito.** Cada teste tem 50-95 amostras em lugares diferentes do mapa. O FPS varia de 4,4 a 7,1 mil draws só pela cena, e os ganhos que medimos são de 0,5-2 FPS.
2. **Otimizamos a CPU com a placa a 99%.** PGO, núcleos, prioridade e contador de PSO não têm como subir o FPS enquanto a GPU é o limite.
3. **Faltava o mapa do tempo da placa.** Sem saber quais passes custam mais na GPU, cada teste é um palpite.

## 3. Método (vale para todo teste daqui para a frente)
1. **Cena fixa:** um save, um ponto e o mesmo trajeto ou câmera parada, 3 minutos.
2. **Medir o ruído primeiro:** rodar a referência duas vezes (A, A). A diferença entre as duas é o ruído. Só aceitar ganho maior que 2x o ruído.
3. **Alternar A B A B** e comparar dentro da mesma faixa de draws (como o Claude Code fez em 09/12).
4. **Uma mudança por teste.** Depois, entrar no padrão só com A/B repetido.

## 4. Onde está o ganho grande: a placa e a camada de tradução
Ordem sugerida:
1. **Mapa da placa:**
   - `LARP_CARD_TIMES=1` e as zonas de GPU do Tracy, na cena fixa → ranking dos 10 passes mais caros.
   - Depois, por pipeline: quais programas (hash) somam mais tempo.
2. **`LARP_HOST_FLOAT=1`** (larp v1.3.0, só NVIDIA):
   - formas nativas de max/min, legacy_mul e med3 nos shaders traduzidos, ou seja, menos instruções por pixel;
   - é exatamente "melhorar a tradução" na GPU, mas recompila os shaders uma vez;
   - o longroad liga isso por padrão em NVIDIA.
3. **PR #2335 (aberto no larpcity):**
   - o buffer de contagem do ray tracing sai da memória do sistema (lida pelo PCIe) e vai para a VRAM;
   - os shaders de RT de tela cheia fazem `InterlockedAdd` nele;
   - no build normal, sem diagnostics, isso pode custar caro num notebook;
   - 61 linhas, fácil de testar.
4. **Shaders de substituição (`shaders/replace/`, por hash) para os programas mais caros:**
   - o caminho que mais rende: o VIctory-lap e o foxhole reescrevem os programas pesados em HLSL nativo a partir da saída descompilada do tradutor;
   - só vale depois do passo 1, nos 3-5 programas que dominarem o tempo.
5. **Lane pairs / wave64 em NVIDIA (wave32):** o #2586, o #432 e o #4326 mexem nisso. Medir o custo dos programas emulados em wave64 nos dados do passo 1.
6. **Configurações que ainda não testamos com a cena fixa:** qualidade de sombra (cascatas têm custo fixo, independente de resolução), RT off de novo com densidade padrão, distância de LOD.

## 5. Base do código
- **larp v1.3.0 saiu em 09/12.** Traz:
  - #2811: corrige objetos pretos ou piscando em NVIDIA, com custo de 0,2 ms;
  - #3838: devolve a câmera do jogo ao FG do Streamline (menos rastros);
  - #484/`LARP_HOST_FLOAT` de volta;
  - chaves de cache mais finas (menos recompilação daqui em diante).
- Proposta: rebasear os nossos commits sobre a v1.3.0 (a branch v126b é a base). Antes, resolver o shader heap da NVIDIA (`larp.exe nv-profile --mb 1024` como Administrador, e conferir no log que mudou de 512).
- PRs abertos do larpcity que valem olhar:
  - #4426: o mip de min/max da sombra do sol fica um texel fora em NVIDIA (correção visual);
  - #4434: o driver não compila o mesmo shader duas vezes (carregamento frio 14% menos CPU);
  - #4391: memória de upload write-back quando a escrita no upload heap é lenta; olhar no log se o notebook mede lento;
  - #2335: acima.
- O CI do fork acusa `host::meter_tests::a_debug_second_leaves_the_host_uncreated`. O teste é do upstream e os nossos commits não mexem nesse código, mas precisa confirmar se falha também na v1.3.0 pura.

## 6. Forks e projetos novos (09/12)
- **Doomsday:** build **privada** de um grupo, sobre o victory-amd do JoshuuDev. O PortWatch verificou em 26/11: ~4 FPS com RT. Não tem código público, então não há o que aproveitar. **Vídeos de "Doomsday Build 0.7.1" para baixar devem ser tratados como suspeitos** (a build é privada).
- **LarpCeption** (larpalpatin, larp): agrega ports do bandaid, jaxe e larp-xmem:
  - libdeflate, decodificador BCPack AVX2, cache de estados D3D12, `LARP_INPLACE`, heapahead, larp-recomp;
  - o #2335 do RT;
  - nada medido; quase tudo é CPU ou carregamento.
- **foxhole** (larp 1.1.9 no Linux, RTX 5060 8 GB): mediana de 40,7 ms. Ideia útil: **`LARP_KEYS`/`LARP_KEYS_UNTIL`, teclas roteirizadas para repetir o mesmo trajeto** (serve para o método da seção 3).
- **VIctory-lap** (RTX 5070, 30 FPS no barco): usa os shaders traduzidos do larp e substituições para o RT do jogo. Arquitetura do VIctory.
- **longroad** (RTX 5080): "float forms" da NVIDIA ligados por padrão, o mesmo que o `LARP_HOST_FLOAT`.
- Outros novos (GMAC no Mac, HalyardPublic AMD, fidelity6, Leonida-Continued, anyxboxseries): nada para NVIDIA/Windows.

## 7. Referências de outros projetos para a camada na placa (09/12, madrugada)
- **shadPS4** (emulador de PS4; tradutor GCN → SPIR-V; GPL-2.0-or-later, compatível com a GPL-3 do larp), `src/shader_recompiler/ir/passes/`:
  - `lower_wave64_pass`: em placa de 32 lanes, o programa roda nativo em wave32, e só as operações de wave inteira (ballot, readlane com lane fixa, mbcnt, elect, wave id) viram troca por memória compartilhada, e só em blocos uniformes;
  - também tem `readlane_elimination`, `inverse_ballot_elimination`, propagação de constantes e DCE no IR;
  - serve para comparar com o caminho de lane pairs/wave64 do larp em NVIDIA.
- **XenosRecomp / UnleashedRecomp** (hedge-dev, MIT):
  - traduz shaders do Xbox 360 para **HLSL** e deixa o DXC otimizar, achatando o fluxo de controle quando é simples;
  - ideia para nós: um caminho híbrido em que os programas mais caros saem como HLSL (substituição por hash, `shaders/replace/`), compilados pelo DXC com otimização, em vez do DXIL emitido instrução por instrução.
- **Mesa ACO**: compilador de RDNA2; referência da semântica das instruções.
- **PIX on Windows**: o larp já encaminha marcadores (`LARP_PIX_MARKERS`). Uma Timing Capture dá o tempo de GPU por evento e por passe, que é o "mapa da placa" do passo 4.1. O suporte ao Nsight Graphics ainda está em PRs abertos (#3434, #4438).
- **XSEmu** (camada para jogos de Xbox Series, citada pelo Windows Central) e **Xodus** (jogos GDK de PC no Linux): não achei código de GPU aproveitável; o Xodus é para jogos de PC, não de console.

## 8. clancy-larp (ka1qux), visto em 09/12, 4h
- **O que é:** fork brasileiro, base larp-amd (a02f916), feito e medido numa RX 7800 XT. Versão 1.6.0 em 09/12. Acompanha os commits do larpcity (#3838, #3033, #2586, #2206, 038c34ec...). GPL-3, a mesma licença.
- **O que aproveitar: o método.** É o que nos falta para parar de andar em círculos:
  - `CLANCY_AB=<s>,<switch>` (`clancy-gpu/src/ab.rs`, 136 linhas): liga e desliga a opção **durante a mesma partida**, em fases alternadas, e loga o tempo de quadro de cada fase. Os dois lados ficam na mesma cena.
  - `CLANCY_METRICS=<csv>` (`metrics.rs`, 142 linhas) + `tools/cmpm.py`: uma linha por present (tempo de quadro, draws, memória, orçamento da placa).
  - `CLANCY_INPUT_SCRIPT` (`gameinput/script.rs`, 457 linhas): controle roteirizado, para repetir o mesmo trajeto sem ninguém jogando.
  - Tempo da placa **por programa** (hash), para achar os shaders mais caros.
- **Achados na placa (AMD, mas a causa vale para NVIDIA):**
  - o tempo da placa se espalha por ~1.400 programas;
  - vários programas de compute traduzidos usam 3-5x os registradores do console e estouram para scratch (ex.: 39f0e9aeb156a61c, 49 → 256 VGPRs). Causa: os desvios "pula se nenhum lane" do console (EXEC, código escalar) viram ifs divergentes de verdade, e valores que no console ficam em SGPR viram valores por lane;
  - passar a tradução por dxil-spirv/SPIRV-Cross/dxc cortou instruções em 3x, mas ficou mais lento: o programa é limitado pelos spills.
  - `HOST_FLOAT` bits 1-2: sem ganho na AMD (na NVIDIA ainda não sabemos).
  - Os vãos entre listas e submissões somam ~4,5 de 26 ms; a ideia deles é juntar submissões seguidas num só ExecuteCommandLists.
- **Achado que resolve o nosso crash da v126b:**
  - o perfil da NVIDIA (shader heap) vale **por nome de exe**;
  - o `nv-profile` registra `larp.exe` e o próprio exe que o roda, então `larp-v1.2.6-perf2.exe`, `larp-tracy.exe` etc. ficam com 512 MiB e caem com 0x887A0005;
  - correção, num PowerShell de Administrador:
    `& "C:\Games\Larp cfn\bin\larp.exe" nv-profile --mb 2048 --exe larp-v1.2.6-perf2.exe --exe larp-v1.2.6-perf.exe --exe larp-tracy.exe --exe larp-pgo-treino.exe`

## 9. JustCity (JustNowaa), visto em 09/12, 4h
- **O que é:** fork turco do **Darner**. O Darner continua o VIctory-NVIDIA (que foi derrubado por DMCA) e hoje fica em git.gtahub.st; é outra camada, não o larp. GPL-3. Último commit em 07/12. Daqui só ideias, não código, como fizemos com a linhagem do VIctory.
- **O mais relevante: foi medido numa RTX 4050 Laptop 6 GB**, o hardware mais parecido com o nosso:
  - mundo aberto 15-20 → ~25 FPS com o preset "Patates"; a casa fica em 23-25 em todos os níveis;
  - tabela do README, sem FG: 4050 Laptop 18-27 (cena 720p, DLSS Qualidade) e 20-35 (540p, DLSS Desempenho);
  - os números da 3050 (16-25 / 19-32) são **estimativa**, não medição.
- **O que o Patates corta** (diz o código: "o quadro anda pelos draws, ~4-5 ms por mil numa RTX 4050"):
  - LOD 0,2 (detalhe até 240 m), small cull 3,5, LOD de veículo 1,5;
  - **uma cascata de sombra de 512, com a menor distância de sombra**;
  - `localShadowQuality=0`, `volumetricsRaymarchQuality=0`;
  - texturas low, 540p com DLSS Desempenho, RT off;
  - metade do trânsito e dos pedestres (isso não usamos).
- **No larp dá para testar como configurações** (o `settings.ini` tem todas):
  - `local_shadow_quality`, `shadow_grass_shadows`, `shadow_soft_shadows`, `shadow_particle_shadows`;
  - `rt_local_shadows`, `rt_dynamic_shadows`;
  - distância e cascatas da sombra do sol: `directional_shadow_quality` low deixou a imagem lavada em 07/12, então testar só as partes;
  - `object_detail_distance`/small cull mais baixos.
  Várias dessas mudam com o jogo rodando (`When::Now`), o que serve para A/B na mesma partida.
- **Referência de camada:** se a 4050 deles faz 20+ na mesma cena em que fazemos 12, vale rodar o JustCity no notebook, numa cena fixa e com a mesma configuração, para ver se a diferença é da camada ou das configurações.

## 10. VODKA (skuza-oss/vodka), visto em 09/12, 4h30
- **O que é:** fork do larp, renomeado para `vodka.exe`, v0.4.6 em 09/12. Medido numa RTX 3070 8 GB + Ryzen 5 7600, Series S, 1080p DLSS Qualidade, RT ligado, sem FG:
  - cidade: mediana de 30,4 FPS contra 25,4 do LarpCity rc.2 (+20%);
  - preparo de CPU 3,9 contra 6,3 ms; 292 MB a menos de VRAM no prólogo.
- **⚠ Usa código do Ocean Drive:** o README credita o OceanDrive (SpaYco) pela compilação assíncrona de PSOs, e o otimizador de DXIL (#3145 do larpcity, que o VODKA inclui) diz no commit que foi portado "de OceanDrive / VIctory-xmem". Pela regra do Fabricio, **não trazemos código do VODKA nem o PR #3145**. Fica só como referência de números e de ideias.
- **Ideias limpas que dá para fazer com código nosso:**
  1. **Contadores do RT:** os 6 shaders de substituição `RaytraceVBuffer` do **próprio larp** (ex.: `shaders/replace/6d7fe7745ab9c6d8.compute.hlsl`) fazem um `InterlockedAdd` por wave no `u252`, um buffer na memória do sistema que só a build de diagnóstico lê. O VODKA mediu esse shader caindo de 0,425 ms de média (1,44 de pico) para < 0,1 ms ao tirar os contadores (numa 3070). No nosso caso: o PR #2335 do larpcity (buffer na VRAM) ou um `#ifdef` nosso que só conta na build de diagnóstico.
  2. **`RAY_FLAG_SKIP_PROCEDURAL_PRIMITIVES`** nos RayQuery dos shaders de substituição, se o jogo não usa primitivas procedurais (conferir antes).
  3. **Cena determinística para medir:** eles usam a **cutscene do prólogo**, que desenha sempre a mesma coisa. Junto com faixas de draws e corridas seguidas com o cache quente. Serve para o nosso método.
  4. **Mais shaders de substituição:** o VODKA tem 117 HLSL contra 88 do larp v1.3.0. Não copiar; escrever os nossos depois do mapa da placa.
- **Geração de quadros INT8 para RTX 30 (`sdli1995/dlssg_for_sm86`):**
  - DLL de terceiros (proxy `version.dll`) que roda a FG da NVIDIA em INT8 nas placas Ampere (a 3050 é sm86);
  - pode baratear a FG na placa, mas é injeção de DLL de terceiros: só testar conferindo o hash publicado e a origem.
