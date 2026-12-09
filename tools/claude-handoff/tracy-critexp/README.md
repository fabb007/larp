# tracy-critexp

Exporta de um `.tracy` (Tracy 0.14.1): threads, zonas, trocas de contexto, plots (`V tempo valor nome`), zonas da placa (`G`) e amostras.

- Build: copiar `src/` para `tracy/src/critexp/` do Tracy v0.14.1 e rodar `cmake -B build && cmake --build build`.
- Uso: `tracy-critexp perfil.tracy saida.txt [nosamples]`
- `analysis/`:
  - `scripts_load.py`: carrega o export;
  - `walk.py`: caminho crítico;
  - `oncpu.py`: tempo rodando, pronto ou bloqueado;
  - `symb.py`: símbolos com o pdb;
  - `cmplogs.py`: tabela A/B dos `play-*.log` (só linhas com >3000 draws).
