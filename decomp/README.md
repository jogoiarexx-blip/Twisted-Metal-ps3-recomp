# decomp/ -- partial decompilation and analysis (hybrid recomp)

Purpose: understand the routines the static recompilation gets wrong, record what is *proven*, and
reconstruct them in C/C++ only when the translation is shown to be incorrect.

* `ppu/`, `spu/`, `rsx/` -- per-function reconstructions (pseudocode, structures, confidence, evidence).
* `analysis/structures`, `symbols`, `callgraphs` -- recovered data structures and provisional names.
* `analysis/local/` -- raw assembly / lifted-code excerpts of the original binary. **Git-ignored; never published.**
* `tests/differential`, `tests/regression` -- original-vs-recomp comparisons and regressions.
* The existing `src/decomp/` (game-code C++ skeleton from earlier sessions) is unchanged; this tree is the
  analysis side that feeds it.

## Function record template

Address / module-or-image / binary hash / control flow / arguments / structures touched / callees /
reconstructed pseudocode / confidence (low|medium|high) / execution evidence / RPCS3 vs RECOMP differences.
Provisional names are prefixed `prov_` and are not final until the purpose is confirmed.

Binary analysed: `PS3_GAME/USRDIR/EBOOT.elf` (BCUS98106 v1.00) sha256
`269642a56f3c70be74df41049876887d07aedd4171ce18a481a05067b1b8564e`.
SPU image naming: lifted dir `spu_NNNN_at_<file offset>`; guest EA = file offset + 0x10000
(e.g. `spu_0004_at_00DAA880` = ELF at EA 0x00DBA880 = runtime "image 5"; `spu_0002_at_00D5CB00` = EA 0x00D6CB00 = "image 3").
