# HYBRID_DECOMP_PROGRESS (branch hybrid/decomp-p0)

Last updated 2026-11-28. Evidence levels: CONFIRMADO / PARCIAL / PENDENTE / NÃO TESTADO.
Binary: EBOOT.elf BCUS98106 v1.00, sha256 269642a56f3c70be74df41049876887d07aedd4171ce18a481a05067b1b8564e.

## Functions analysed
| Function | Where | Status | Doc |
|---|---|---|---|
| prov_hkSemaphore_release | SPU image 5 (EA 0xDBA880) LS 0x4AE0/0x4B50/0x4B98/0x4C10 | PARCIAL (high confidence on structure) | decomp/spu/image_05/havok_semaphore_and_ticket_lock.md |
| prov_hkCriticalSection lock/unlock | image 5 LS 0xD048..0xD294 | PARCIAL | same |
| PPU consumer/getNextJob-with-wait | func_00A27F38 (ppu_recomp_004) | PARCIAL | to document |
| PPU helper thread loop | func_00A1B850 | PARCIAL | to document |

## Structures
Semaphore word `port(8)|flag23|waiters(7)|count(16)`; ticket lock = two halfwords (serving,next) at queue object +0x60.

## Hypotheses
* CONFIRMADO: image-5 workers lock/unlock correctly, observe an empty job list (header identical in 1946 observations) and exit rc=0.
* CONFIRMADO: PPU main thread blocks as consumer on a semaphore (word 0x12010000, waiting for a release that never arrives).
* DESCARTADO: lock/ticket corruption, atomic reservation failure (PUTLLC retries behave).
* PENDENTE: who publishes jobs (PPU producer / helper thread callbacks / image-3 events port 16) and the first divergence.
* PENDENTE: SPU lifter microtests vs interpreter.
* Artificial semaphore release (EVT_SEM_FORCE) is diagnostic only, never a fix; disabled by default.

## Fixes this branch
None to runtime yet (analysis/docs only). Earlier branch diag/uiattract-status: diagnostics + launcher cleanup (no forced transitions).

## Checkpoints
CP-DECOMP-01 PARCIAL (documented routines; exit condition = empty job list). CP-02..12 NÃO ATINGIDOS.

## Scores (0-10)
Boot/menu 7, SPU sync understanding 5, Havok jobs 1, Sweet Tooth/vehicle 3D 0, arena/gameplay 0, RSX fidelity 4, video 2.

## Next blockers
Find the job producer; Sweet Tooth 3D (may be 1.06-only); video stops ~74 frames; state-aware pad navigation.

## Update 2026-11-28 (perf recovery, navigation, 3D evidence)

### CP-PERF-01 / CP-PERF-02 -- CONFIRMADO
* Cause: not a code regression. The runtime's `ps3_log_verbose()` defaults to VERBOSE whenever stderr is redirected
  (per-job `[spurs-job]` lines, per-wait lines, all through one FILE lock). Same exe, same menu scene, A/B measured:
  redirected stderr (verbose) 1-2.6 fps  vs  `PS3_VERBOSE=0` 35-41 fps. Old exe (Nov 26) and current build are equal (A 37-41 vs B 35-40 fps).
  ZwWriteFile showed up as 20-27% of the JobQueue worker samples with an external thread sampler.
* Fix (commit 6738f2b): `boot_main.cpp` defaults `PS3_VERBOSE=0` unless set; diagnostics opt in with PS3_VERBOSE=1.
  Verified: default-launched, redirected exe 37-40 fps at the menu (before: 2.5).
* Profiles: `tools/perf/run_profile.ps1 -Profile Release|Diagnostic` (Release strips SPU_ATOM_*, PPU_WWATCH, EVT_*, TM_* tracing env).
  FPS here is the menu scene (2D UI + video-less), not gameplay; no gameplay FPS claim.
* Tools: `tools/perf/sample_threads.ps1` (+`resolve_map.py` with the build's .map), `TM_JQ_STATS=<s>` (JobQueue per-binary wall vs cycles),
  `PS3_SAMPLE` wired into boot_main. Findings left for CP-PERF follow-up: main thread polls JQ try-sync at 150 us
  (sys_timer_usleep busy-wait) and 80% of its frame is that wait; JQ jobs cost ~17.5 Mcycles CPU but ~77 ms wall (workers block);
  `sys_lwcond_wait` is a 1 ms Sleep poll; `calloc(256 KB)` per SPURS job.
* Local runtime diagnostics (EVT_WAIT_R31, SPU_ATOM_AUTO, PPU_STWCX_COH_ALWAYS, EVT_SEM_FORCE) are all env-gated; none was set in these runs.

### CP-TEST-01 -- CONFIRMADO (5/5 clean runs; 2 launch-race "EXITED in 0s" were a harness kill race, fixed with WaitForExit)
`tools/nav/nav_driver.ps1`: observes the real UiState vtable + mode-select cursor (UiState+0x220 high byte) + Game::update tick via the
observation-only `TM_NAV_STATE` record, answers through original cellPad (`PAD_FILE`), waits for state stability, confirms each response,
retries, reports BLOCKED. No changeState/forced world/timers-only. Reaches `Game::update tick 1` in ~65-80 s. Finding: cursor 1=STORY (cinema 0xCED4B0),
2=CHALLENGE (-> GameSetup 0xCED630), 3=TRAINING submenu (0xCF00A0). Earlier flaky runs were a held DOWN autorepeating (12-poll hold at low fps).

### CP-3D-01 -- PARCIAL (strong evidence, cause not yet isolated)
RSX draw CSVs (RSX_DRAW_CSV + GATE) of the main menu (frame 1187: 64 executed draws) and the vehicle-select screen (frame 1263: 169 draws):
**all draws go to the single UI surface 0xAB0000, zero depth-tested draws, no zeta, no second render target.** The PPU never submits a 3D scene pass
(situations A/B/C; D/E/F -- shaders, RT composition, SPU jobs -- are not the first failure). Vehicle models are never requested: `cars/<name>.psarc`
opens only at `WorldLoader::loadGame`, while the select screen opens only `cars/*/*.rtt` textures. The ui archive has ui_sweet/grim/dollface.ltn (1.00 data has the
menu-character lighting files). RPCS3 reference ran 1.06; no 1.00-vs-1.06 conclusion yet.
Next: trace the VehicleSelect `onEnter` (func_0048C8BC) / viewer creation for the car-model request and why it is skipped.

### Havok (CP-SPU-*) -- NÃO ATINGIDO. After game entry the screen is black and fps falls 36 -> 2.3 (main blocked on the Havok semaphore, as before).

### VehicleSelect trace (TM_VEHTRACE, 2026-11-28) -- negative result
`func_0048C8BC` (onEnter) runs once and `func_0048D728` (update) runs every frame. The car-manager calls it makes (`func_003CD088`, `func_003CCEE8`,
`func_003CCA3C`, manager 0x17F5D690 = [0xF42288], index 0x0A) are a state/priority table writer (uses the RNG, array at 0x179D8D0), NOT a model-load request:
no `cars/*.psarc` open follows. So the viewer's model request is not on this path; the model loader is elsewhere. Next: capture the guest stack when
`cars/muscle.psarc` is opened at loadGame to find the real loader, then check whether VehicleSelect should call it.

### Loader identification (FS_CALLER=1 FS_STACK=muscle.psarc, 2026-11-28)
`cars/muscle.psarc` is opened "by func_00692918+0x836E" on the MAIN guest thread, chain func_0010F388 < func_0064BA08 < func_0064C23C (frame loop).
So the archive loads are a request pump inside the frame callee `func_00692918` (the same function the TM_THREADMAP counters track), which drains a queue
filled elsewhere (WorldLoader::loadGame fills it with the in-game car list). The car-archive path strings are `cars/`, `rcars/`, `cars/skpacks/` at ELF offset 0xC6E2A0.
Open question: whether VehicleSelect ever enqueues a request for the displayed car (the queue is empty or never enqueued during the select screen). Next: dump the
request queue of func_00692918 during VehicleSelect vs during loadGame to see what an entry looks like and who writes it.

### Archive-request chain (TM_STREAMCHAIN, 2026-11-28) -- corrects the previous entry
The earlier "opened by func_00692918+0x836E" attribution is an artefact of the function-extent table (func_00692918 is a 12-byte stub). Real chain for every archive stream
open (ui, globals, cars/*, rcars/*, levels/*): `func_00360888 -> func_0035FD84 -> func_0035FB1C -> func_00360C3C (ArchiveLoader open)`. `ui`/`globals` open at boot; the `cars/`,
`rcars/` archives and the level only at `WorldLoader::loadGame`. The vehicle-select screen opens no archive in RECOMP.

### CP-3D-01 differential vs RPCS3 -- CONFIRMADO (file sequence)  [RPCS3 1.06 reference, keyboard-driven via tools/rpcs3/rpcs3_nav.ps1]
RPCS3 log (sys_fs_open, ref100 copy, run navigated menu -> mode select -> setup -> vehicle select -> loadGame): after `ui/ui.ltn` (1:05) the original opens only
`sky_shell.rtt`, `shell_mc2.xvag`, `storybkg_st.rtt`; **no `cars/*.psarc` or other geometry opens until `shell_into_game` / loadGame (3:09)**, where `cars/trailer|suv|fodder.psarc`, `rcars/*`,
`chars/suburbs_ai.psarc` and `levels/suburbs.psarc` open -- exactly RECOMP's pattern. So "model never requested" (situation A) is NOT the divergence: the original also loads no
car/character geometry files for the menu/vehicle-select scenes. Their geometry must already be resident from the boot-time `ui` archive (ui.ngp 59 MB / ui.vram), and the missing piece in RECOMP is
the PPU-side scene submission (no depth-tested 3D pass is ever issued, see CP-3D-01 draw CSVs). Next: find the 3D-viewer render entry (the pass that sets a zeta/depth target) in the UiState render
path and why it is skipped (gate/flag, or a job result it consumes).
Caveat: reference is the 1.06 patch build; 1.00 does not boot in RPCS3.

### Scene-pass trace (TM_SCENEPROBE / TM_SCENEGATE / TM_WORLDRC_NATIVE, 2026-11-28)
* `func_0020C7F8` (world step) native return is already 1 in the menu: the project's "force return 1" is a no-op, not the cause (TM_WORLDRC_NATIVE=1 shows rc1=201/201).
* 91 lifted functions emit the RSX depth-test-enable method (tools/gen_scene_probe.py). In the menu 25 of them run every frame (the 2D/UI state setters, ~315 hits/10 s each);
  66 never run, among them the roots `func_00146018`, `0017CB08` (-> 0017A638, 0017BB68), `001920D8`, `002CAFA0`, all called ONLY from `func_0010FD68`, plus `001F33E0`/`002D7C10`
  (caller 001F3940), `0042C668`/`0042CACC` (0042CD88), `0056B4DC` (0056C59C), `005544F8`/`005AA100` (0065DED0), `00648AC4` (0065FC78).
* `func_0010FD68` (scene render; called each frame from func_0064BA08 at lr 0x0064BD10, frame object 0x011D7960) IS entered and its two early-out gates are open
  (`this+0x1148`=1, byte 0x00F2C43A=1). It then loops `i < [0x01A05C94]` (count byte, =1) over the pointer table at 0x01A00000 (`func_006ADB00(i)`), and renders an entry only if `entry+0x8C == 4`.
  In the menu/vehicle-select the table entry points at non-view memory that changes between frames (0x15B5C910, 0x0178A0D0, NaN floats; +0x8C = 0): the entity list the renderer walks holds no 3D view/player.
* So the 3D menu/showcase is not drawn because no 3D entity is registered in that table (or it is drawn by one of the other never-run roots). The question to answer next is who
  populates `[0x01A00000 + 4*i]` / `[0x01A05C94]` (func_006AD9EC/6ADA38/6ADB40 family) in the original, i.e. what RPCS3 has there at the menu.
* A diagnostic world-forcing run (TM_FORCEWORLD) was NOT used: the project rules forbid forced transitions as evidence.

### RPCS3 guest-memory comparison and camera root cause (2026-11-28) — CP-3D-02 PARCIAL
Method: `tools/rpcs3/rpcs3_peek.ps1` reads the guest memory of the running reference RPCS3 (ReadProcessMemory, read-only; guest base found via the ELF
header at guest 0x10000; UI state found by scanning for UiState vtables because RPCS3.log is exclusively locked while running). `tools/rpcs3/rpcs3_nav.ps1` now
drives RPCS3 to the main menu through that state. Evidence (RPCS3 at the main menu, Sweet Tooth on screen):
* Correction of the previous section: the pointer table is at **0x01A05CF0** (`func_006ADB00(i)` = `[0x01A05CF0+4*i]`), not 0x01A00000; count word at 0x01A05C94 is 1.
  Entry 0 = 0x0178A0D0 in BOTH RPCS3 and the recomp: it is a **camera/viewport object** (matrices at +0x80..), and `+0x8C == 0` in RPCS3 too. So the `+0x8C == 4`
  test in `func_0010FD68` is not what draws the menu character in the original; "empty entity table" was the wrong reading.
* RPCS3 camera: projection lane `[0x0178A0D0] = 0x40093F99` (2.156); params at +0x320.. = aspect 0.5625 (0x3F100000), hfov 50 (0x42480000), vfov 29.4 (0x41EB28E0),
  tan(hfov/2)*aspect 0.262 (0x3E864BEF), near 1.0, far 25000. `func_0066D7F8` computes `1/tan(vfov*pi/360)*aspect` = 2.156.
* Recomp (before the fix): same object `[0x0178A0D0..0xDC] = 7FC00000` (NaN) and +0x320 / +0x328 / +0x32C = **0**. Chain traced with PPU_GUARD_EA / PPU_WWATCH / TM_PEEK:
  `func_006ADAA4` (camera registration: stores the camera in the table and calls `func_0066DC20(cam, aspect=[0x01A05D04])`) read aspect = 0.
* Cause: `0x01A05D04` is the video ASPECT float (set to 0.5625 by `func_006AD740`/`006AD548`; RPCS3 keeps it 0.5625), but `tm_movie_flag_clear()` (hooks on func_004AA780,
  004AAA98, func_006AD8E8 ["MoviePlayer::a"], func_006ADA38 ["MoviePlayer::b"], tm_fe_tick) zeroed it on every call, believing it was a "movie active" word. 006AD8E8/006ADA38 are really
  viewport/aspect accessors. Every camera therefore got aspect 0 -> `tan`-based projection NaN.
* Fix (commit with this section): the zeroing is now OFF by default (`TM_MOVIE_ZERO=1` restores the legacy behaviour). Result: `[0x0178A0D0] = 0x40093F99` bit-identical to RPCS3;
  full natural navigation (tools/nav) still reaches Game::update; in-game screen unchanged vs before (HUD, black world).
* Visual effect: the menu composition changes (the screen-space post pass now produces output; its known vertical streaks become visible, the border brightens) but **Sweet Tooth is
  still not drawn** and there are still 0 depth-tested draws per frame (RSX_DRAW_CSV, 30-frame window: 0 of ~96 draws/frame, all to UI surface 0xAB0000). The camera was necessary,
  not sufficient. Status: the NaN camera is fixed (CONFIRMADO); menu 3D character (CP-3D-02/03) still PENDENTE; the character's draw path is still unidentified (the original's menu loads
  no mesh files, so it comes from data already resident from boot / ui.psarc).
* Next: find in RPCS3 which render root actually submits the Sweet Tooth draws (RSX capture or draw-call counter per root) and why the recomp does not enter it.

### RPCS3 vs recomp memory diff at the main menu (2026-11-28) — result: no missing init found
Tools: `TM_DUMPMEM=<hexaddr>:<hexlen>[,..]` (+`TM_DUMPMEM_AT=<tm_fe_tick call#>`) writes guest ranges from the recomp; `rpcs3_peek.ps1 -DumpAddr/-DumpLen` reads the same ranges from RPCS3
(first row of the RPCS3 text dump is lost by the script: re-add 16 bytes when diffing). Ranges 0x011D7000 (frame object 0x011D7960 + stage tables), 0x01A05000 (view/aspect/cube tables), 0x014BE000 (UI world).
* Frame object, stage tables and UI world are equal modulo heap-base high bytes (0x11/0x15/0x18xxxxxx in the recomp vs 0x40/0x44/0x47xxxxxx in RPCS3) and a few timing-dependent words.
* View table: RPCS3 entry0 = 0x0178A0D0 (camera); the recomp entry0 alternates between 0x0178A0D0 and other objects over time. Safe-area rect at 0x01A05D70 = (39,24,1202,672) in RPCS3 vs (0,0,1280,720) in the recomp (display safe-area; not 3D-critical).
* Apparent differences at 0x01A05DE0 (unit-cube corner table + flag built lazily by func_006AE9F0) and 0x019ED717 (lighting-present flag set by func_003B85D4 -> func_0069FD44) were TIMING artefacts of the dump:
  a TM_PEEK timeline in a normal run shows both get set (flag=1, ±1.0 corners) and func_0069FDC0/006A1360/00647718 are entered every frame (TM_SCENEPROBE). The per-frame scene stages therefore run.
* Conclusion: static state at the menu matches the original; the divergence is in what those stages DO with it (they submit no depth-tested draws). Next options: per-stage draw/vertex counters in RPCS3
  (needs an RSX frame capture, GUI-only) or tracing inside func_0069FDC0 (loop at loc_006A0FD8 that calls func_006AE9F0) to see how many items it iterates in the recomp.
