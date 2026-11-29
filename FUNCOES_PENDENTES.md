# Funcoes Pendentes / Incompletas - Twisted Metal 2012 Recomp

Atualizado em 2026-11-29. Classificacao: PENDENTE / EM ANALISE / PARCIALMENTE TRADUZIDA / TRADUZIDA / VALIDADA.

## Seis funcoes nativas comparadas com o corpo levantado (2026-11-29)

O texto em `func_*_lifted` foi extraido de `src/recomp` e comparado com o C nativo.

- func_004740EC, func_004AA5D8, func_00980B20 — VALIDADA. O corpo levantado das tres e o mesmo despejo de argumentos na pilha (r3 = r1, `std` de r5..r10 em +0x40..+0x68). O C nativo em `hle_extra.cpp` repete isso e mantem o gancho `TM_GAMELOG`.
- func_0064C410 — VALIDADA. `lis r3,0x191` / `li r4,1` / `stb r4,-0x377(r3)` grava 1 em `0x0190FC89` e deixa r3/r4. A versao anterior so gravava o byte e perdia os registradores. Agora `tm_guest_0064C410`.
- func_00692918 — VALIDADA. `lis r4,0x19F` / `stw r3,-0x4130(r4)` grava r3 em `0x019EBED0` e deixa r4 = `0x019F0000`.
- func_00692924 — VALIDADA. Soma `-16688` em r4 (XER CA ligado) e grava o byte de r3 em `0x019EBED3`.

Teste: `tests/ppu/native_stores_test.cpp` (`native_stores_test ok`).

## Traduzidas nesta sessao (nativas, substituindo weak no-op)

- func_0064C410 (loadBar::finish) - VALIDADA, byte 1 em 0x0190FC89, r3/r4 preservados como no corpo levantado
- func_00692924 (avi) - VALIDADA, byte em 0x019EBED3, r4 e XER CA como no corpo levantado
- func_004B6580 (Movie::d) - vm_write8(gpr3+0xCC, gpr4)
- func_00360F68 (AL::f68) - leitura condicional
- func_005A9034 (cw) - bit test/mask
- func_007556B4 (fiosBaseCtor) - magic constants FI.../ob j
- func_0076756C (elemCtor) - init de estrutura FIOS
- func_004740EC - VALIDADA, igual ao corpo levantado
- func_004AA5D8 - VALIDADA, igual ao corpo levantado
- func_00980B20 - VALIDADA, igual ao corpo levantado
- func_00692918 (avi) - VALIDADA, palavra em 0x019EBED0, r4 como no corpo levantado

## 1. Weak Fallbacks (no-op) restantes - 119 funcoes

Agrupadas por faixa de endereco (primeiros 3 digitos hex).

### 0x012xxx - 1 funcoes

func_000120C4

### 0x059xxx - 1 funcoes

func_00059F6C

### 0x05Axxx - 2 funcoes

func_0005A028, func_0005A82C

### 0x081xxx - 1 funcoes

func_00081D88

### 0x0CBxxx - 1 funcoes

func_000CBC3C

### 0x0DBxxx - 1 funcoes

func_000DB394

### 0x10Cxxx - 1 funcoes

func_0010C898

### 0x10Exxx - 1 funcoes

func_0010E57C

### 0x111xxx - 1 funcoes

func_001111EC

### 0x14Bxxx - 1 funcoes

func_0014BCA8

### 0x1DBxxx - 3 funcoes

func_001DB4FC, func_001DB604, func_001DB6B8

### 0x20Cxxx - 5 funcoes

func_0020C26C, func_0020C33C, func_0020C478, func_0020C698, func_0020C7F8

### 0x299xxx - 1 funcoes

func_002997B8

### 0x2B8xxx - 1 funcoes

func_002B8F38

### 0x349xxx - 1 funcoes

func_003499E0

### 0x34Fxxx - 1 funcoes

func_0034F060

### 0x35Fxxx - 2 funcoes

func_0035FBFC, func_0035FD84

### 0x360xxx - 6 funcoes

func_003609AC, func_00360B90, func_00360C3C, func_00360E84, func_00360EBC, func_00360F88

### 0x361xxx - 2 funcoes

func_0036168C, func_00361750

### 0x362xxx - 3 funcoes

func_0036204C, func_003622B0, func_0036255C

### 0x3A7xxx - 1 funcoes

func_003A78C8

### 0x3A8xxx - 3 funcoes

func_003A82C8, func_003A87C4, func_003A8A20

### 0x3A9xxx - 1 funcoes

func_003A9050

### 0x3AAxxx - 1 funcoes

func_003AA034

### 0x3BExxx - 2 funcoes

func_003BE230, func_003BE810

### 0x3C0xxx - 1 funcoes

func_003C00FC

### 0x3C2xxx - 1 funcoes

func_003C24B4

### 0x3D4xxx - 1 funcoes

func_003D40E0

### 0x3D7xxx - 1 funcoes

func_003D7BE0

### 0x3F1xxx - 1 funcoes

func_003F1AF0

### 0x3F3xxx - 1 funcoes

func_003F33D0

### 0x474xxx - 6 funcoes

func_004740EC, func_00474110, func_00474198, func_0047447C, func_00474710, func_00474A68

### 0x475xxx - 2 funcoes

func_00475150, func_00475450

### 0x4AAxxx - 3 funcoes

func_004AA5D8, func_004AA780, func_004AAA98

### 0x4B6xxx - 1 funcoes

func_004B6270

### 0x4BDxxx - 1 funcoes

func_004BDA30

### 0x4DBxxx - 2 funcoes

func_004DBB70, func_004DBEC4

### 0x4DCxxx - 1 funcoes

func_004DCB4C

### 0x4DDxxx - 3 funcoes

func_004DDCE0, func_004DDD04, func_004DDFD0

### 0x514xxx - 1 funcoes

func_00514EF8

### 0x56Exxx - 1 funcoes

func_0056EF3C

### 0x56Fxxx - 1 funcoes

func_0056F7B0

### 0x5A0xxx - 1 funcoes

func_005A0AA0

### 0x5A9xxx - 1 funcoes

func_005A92A0

### 0x5B1xxx - 1 funcoes

func_005B1D64

### 0x5BAxxx - 1 funcoes

func_005BA908

### 0x5BBxxx - 1 funcoes

func_005BB358

### 0x5CAxxx - 1 funcoes

func_005CAEA0

### 0x5F8xxx - 1 funcoes

func_005F8FF4

### 0x606xxx - 3 funcoes

func_00606B6C, func_00606CE4, func_00606F78

### 0x607xxx - 1 funcoes

func_00607670

### 0x60Exxx - 1 funcoes

func_0060E500

### 0x610xxx - 1 funcoes

func_006107E8

### 0x617xxx - 1 funcoes

func_00617730

### 0x62Exxx - 1 funcoes

func_0062EB40

### 0x64Bxxx - 1 funcoes

func_0064BA08

### 0x667xxx - 1 funcoes

func_00667DF8

### 0x669xxx - 1 funcoes

func_00669F8C

### 0x66Dxxx - 1 funcoes

func_0066DD48

### 0x670xxx - 1 funcoes

func_00670C10

### 0x671xxx - 2 funcoes

func_00671560, func_00671698

### 0x676xxx - 1 funcoes

func_00676ED8

### 0x678xxx - 1 funcoes

func_00678CE8

### 0x681xxx - 1 funcoes

func_00681630

### 0x693xxx - 2 funcoes

func_00693600, func_00693AD0

### 0x6A1xxx - 1 funcoes

func_006A1FC8

### 0x6A9xxx - 1 funcoes

func_006A9430

### 0x6ACxxx - 1 funcoes

func_006AC648

### 0x6ADxxx - 2 funcoes

func_006AD8E8, func_006ADA38

### 0x767xxx - 1 funcoes

func_007675D0

### 0x76Bxxx - 1 funcoes

func_0076B66C

### 0x76Cxxx - 3 funcoes

func_0076C534, func_0076CB00, func_0076CDF4

### 0x779xxx - 1 funcoes

func_00779C18

### 0x77Axxx - 1 funcoes

func_0077A088

### 0x799xxx - 2 funcoes

func_00799B5C, func_00799EF0

### 0x79Axxx - 2 funcoes

func_0079A1D8, func_0079A634

### 0x980xxx - 1 funcoes

func_00980B20

### 0x997xxx - 1 funcoes

func_0099790C

### 0x9B2xxx - 2 funcoes

func_009B2574, func_009B2784

### 0x9BBxxx - 2 funcoes

func_009BBE60, func_009BBFB8

### 0x9CFxxx - 1 funcoes

func_009CF718

### 0x9D4xxx - 1 funcoes

func_009D4200

### 0x9D7xxx - 1 funcoes

func_009D7B08

### 0x9D9xxx - 1 funcoes

func_009D9590

## 2. Funcoes PARCIAL documentadas (HYBRID_DECOMP_PROGRESS.md)

| Funcao | Onde | Status |
|---|---|---|
| prov_hkSemaphore_release | SPU image 5 (EA 0xDBA880) | PARCIAL |
| prov_hkCriticalSection lock/unlock | image 5 LS 0xD048..0xD294 | PARCIAL |
| PPU consumer/getNextJob-with-wait | func_00A27F38 (ppu_recomp_004) | PARCIAL |
| PPU helper thread loop | func_00A1B850 | PARCIAL |

## 3. Imports HLE nao resolvidos por nome (5)

- cellPrx_PsnEula: 0x6a98182e, 0xe26bb117
- sysPrxForUser: 0x9fb6228e (x3)

## 4. Bloqueios conhecidos (KNOWN_BUGS / FIRST_PLAYABLE)

- TM-06 Selecao de veiculos: PARCIAL (veiculos 3D nao aparecem; bloqueio em func_00645708).
- TM-07 Carregamento da primeira fase: PARCIAL (arena 3D nao emite batches).
- TM-08 Primeiro gameplay: PENDENTE (bloqueado por TM-06/TM-07).
- Cena 3D nao renderiza: 0 draws com depth-test; entidade de camera NaN corrigida, mas pass de cena nao identificado.
- Havok SPU jobs: NAO ATINGIDO (main thread bloqueado no semaforo).
