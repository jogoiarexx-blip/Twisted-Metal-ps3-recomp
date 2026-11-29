# AUDIO_PROGRESS — BCUS98106 v1.00

Atualizado em 2026-11-29. Estados: **CONFIRMADO**, **PARCIAL**, **PENDENTE**. Esta página descreve o caminho de áudio do jogo, separado do áudio de cinema (`cellAdec`).

## Identidade do middleware

- **CONFIRMADO no EBOOT 1.00** (`PS3_GAME/USRDIR/EBOOT.elf`, SHA-256 `269642a56f3c70be74df41049876887d07aedd4171ce18a481a05067b1b8564e`): strings `BoomRangBuss` (offset ELF `0xCEB4D8`), `SCREAM Version` (`0xCE8D70`), `Crossfader Version` (`0xCC6550`) e `SndStreamEx Version` (`0xCF9BC8`).
- **CONFIRMADO na referência RPCS3 1.00**: `D:/tm_rpcs3_ref100/log/RPCS3.log` linhas 95–97 registra `APP_VER=01.00`; `TTY.log` identifica BoomRangBuss (BRB) 1.0.33, SCREAM 7.0.51, Crossfader 6.2.23 e SndStreamEx 7.0.51. BRB abre uma saída PCM estéreo a 48 kHz e cria `brbDriver`/`brbClient` (RPCS3.log linhas 18314–18379).
- As importações `cellAudio` são o dispositivo de saída; `cellAdec`/`cellPamf`/`cellDmux` pertencem também ao caminho de vídeo. Os bancos `.bnk` e `.xvag` pertencem ao sistema BRB/SCREAM; não há evidência para atribuí-los a FMOD ou Wwise.

## Primeira divergência PPU/HLE comprovada

O caller 1.00 `func_004DD96C` chama o NID `0x95180230` em `0x004DD9C8`. O trace anterior à correção (`build/audio_diag/brb_baseline.log`) mostra `r4=2`, `r5=0x00330000`, `r6=6`, `r7=50`, `r8=0`, `r9=0`. [A assinatura interna usada pelo RPCS3](https://github.com/RPCS3/rpcs3/blob/master/rpcs3/Emu/Cell/Modules/cellSpurs.cpp) é `_cellSpursAttributeInitialize(attr, revision, sdkVersion, nSpus, spuPriority, ppuPriority, exitIfNoWork)`. A HLE local em `D:/ps3recomp/libs/spurs/cellSpurs.c` encaminhava o NID como se tivesse a assinatura pública de cinco argumentos; assim interpretava `revision=2` como `nSpus=2`.

No mesmo jogo 1.00, o RPCS3 cria `SPUx6_CellSpursKernel0..5` (RPCS3.log linhas 16930–16942). O RECOMP criava `SPUx6_` com 2 SPUs, e BRB emitia `spuIndex 5 ... may cause problems`. O wrapper em `src/audio/spurs_attr_abi.cpp` remapeia os registradores dessa importação e preserva o construtor existente de atributos; não fixa a contagem em 6. Teste sintético cobre chamadas com 6 e 4 SPUs em `tests/audio/spurs_attr_abi_test.cpp`.

## Limite atual do sinal

Na medição baseline, `cellAudio` abriu a porta e o backend Windows consumiu 187,6 blocos/s (alvo 187,5) sem frames descartados, mas **100% dos blocos eram silenciosos** e o anel da porta estava vazio (`[audio-ring] ring=[........]`). Isso localiza o silêncio antes da saída do PC. `src/boot_main.cpp` define `TM_BRB_SILENT=1` e `TM_BRB_PARK=1` por padrão; `func_009CF718` retorna sem misturar e `func_009D7B08` estaciona o driver. Esses desvios preservam o progresso atual e não são uma implementação de áudio. O comentário em `src/hle_extra.cpp` aponta uma espera por jobs WWS SPU ainda sem conclusão; esta hipótese requer trace após corrigir o ABI.

O carregamento completo dos nove bancos comuns consta em `CURRENT_STATE.md` e `KNOWN_BUGS.md`, mas a medição acima foi feita com `TM_GAMELOG=0`; ela não comprova por si só eventos, decodificação ou PCM válido. Nenhum segmento proprietário foi exportado.

## Próxima comparação necessária

1. **PARCIAL, 2026-11-29.** O `build/twistedmetal.exe` Release, com o registro chamado em `boot_main`, imprime `AttributeInitialize(nSpus=6)` e `Initialize "SPUx6_" ... nSpus=6` no boot de `PS3_GAME/USRDIR/EBOOT.elf`. O `build/audio_diag/twistedmetal.exe` anterior ainda imprimia `nSpus=2`: o objeto de `boot_main` foi compilado depois do link, então aquela imagem não chamava o wrapper. O aviso `spuIndex 5` e o primeiro bloco PCM não nulo ainda não foram medidos neste executável.
2. Em sessão diagnóstica opt-in, executar `TM_BRB_SILENT=0`, `TM_BRB_PARK=0`, `AUDIO_PEAK=1`, `AUDIO_RATE=1` e observar `func_009CF718`, `func_009D9590`, jobs WWS e o primeiro bloco não nulo no anel.
3. Se a mixagem bloquear, rastrear o job concreto e seu sinal de conclusão. Corrigir o produtor/consumidor comprovadamente divergente antes de considerar a reprodução original funcional.

## Checkpoints

- **CP-AUDIO-01: CONFIRMADO** — middleware e caminho BRB → `cellAudio` → backend identificados.
- **CP-AUDIO-02..05: PENDENTE** — nenhum PCM original válido ou som audível demonstrado no RECOMP.
