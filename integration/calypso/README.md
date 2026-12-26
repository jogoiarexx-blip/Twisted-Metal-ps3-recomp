# Descompactador do Calypso integrado

O projeto usa `src/tm_inflate_fast.cpp`, derivado do Calypso, como primeira tentativa de descompactação no caminho `tm_inflate` já usado pelo runtime. Quando a rotina rápida retorna erro, o decodificador anterior é executado; entradas e saídas sobrepostas são copiadas antes de qualquer tentativa. A integração não usa offsets do jogo e não depende de uma versão de EBOOT. Licenças e origem: `integration/upstream/NOTICES.md`.

Execute `python3 -m unittest discover -s integration/calypso -p 'test_*.py' -v` em Linux com g++ e Python. Os testes usam fluxos sintéticos zlib e DEFLATE puro, múltiplos níveis de compressão, entradas aleatórias, saída curta e buffers sobrepostos. Os testes não demonstram velocidade no jogo nem substituem build Windows e playtest com o disco próprio. Os demais recursos do Calypso não foram transferidos. Não há certificação de ausência de interpretação SPU.
