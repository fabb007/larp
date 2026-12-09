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
