# ZAYKKO Runtime: source and performance foundation

## Source dependency

Leila pins `trustno1-coder/VIctory-NVIDIA` commit `9300875049fe674708747f12e1a5939344906de7` in `engine/BASE`. `engine/build.ps1` checks out that commit, applies the 32 numbered patches in `engine/patches`, then builds package `victory` with the pinned Rust 1.98.1 toolchain. The Leila checkout has no Git submodules or LFS objects. Its launcher is a Rust/Tauri application with a React/TypeScript interface. `scripts/release.ps1` builds the engine and launcher, then publishes to the author's repository; do not run it for this fork.

The upstream engine URL returned GitHub HTTP 403 with a DMCA takedown notice on 2026-12-02. The exact base commit was present in a previously downloaded local Git object database. A clean checkout of that commit, without that repository's later changes, accepted all 32 Leila patches and built `victory.exe`. `engine/work` and `launcher/src-tauri/resources/engine` are ignored build directories. Neither belongs in a public commit.

## What the patches change

| Area | Patches | Observed scope |
| --- | --- | --- |
| Draw submission and GPU synchronization | 0002, 0010, 0022 | Busy-scene draw handling, small placed copies/fills without per-flight waits, render-target settle and texture slot states. |
| Texture and VRAM behavior | 0004, 0022 | Water resource handling, card memory budget policy, idle texture slots, waiting-slot fallback. |
| RAM and CPU copies | 0007, 0012, 0026–0030 | Batched refresh checks, sweep timing, memory-pressure release, AVX2 comparisons, dirty-page and write-watch handling. |
| Shaders and pipelines | 0005, 0006, 0008, 0011, 0013, 0014 | Wave-width translation, pipeline-library sampler retention, shader semantics, preload selection. |
| Frame pacing and telemetry | 0007 | Frame-time distribution logging; this does not add GPU timestamps. |
| Input and UI | 0017–0020, 0032 | Mod menu, keyboard and mouse launcher enablement and bindings, game window branding. The base engine's mouse path samples and recenters the cursor; these patches do not implement Raw Input. |
| DLSS and frame generation | None directly | The launcher passes existing engine switches and uses NVIDIA Streamline files. No Leila engine patch implements DLSS or frame generation. |
| Other visual or save behavior | 0001, 0003, 0009, 0015, 0016, 0021, 0023–0025, 0031 | Watchdog switch, visual fixes, save diagnostics/export, naming. |

Patch 0022's waiting-slot fallback and the base mouse sampling path deserve visual and input tests under long frames. Neither is a confirmed defect. The release script is hardwired to the author's GitHub repository; it must not be used to publish this fork.

## Existing-run evidence and limits

The source meter increments once after each base swap-chain `Present`; DLSS frame generation may show additional frames. The existing game log's 513 windows with at least 1,000 draws/frame have a median 12.4 base presents/s and 80.9 ms/base frame. The median host CPU preparation is 58.4 ms/base frame, including 30.8 ms for copy preparation and 3.4 ms for texture preparation. These are host timers; the copy and texture components overlap the preparation total, and the logged "on the GPU" value is a host wait, not GPU execution. The log lacks street/car/boat/shooting markers, so it cannot identify scenario-specific causes or prove an FPS gain.

The installed launcher is about 20 MiB working set when idle. Its UI starts a canvas animation that runs up to 40 times/s while the game is active. The fork pauses that animation while the game runs; the effect on game FPS is unmeasured. One startup update check is present, with no recurring update poll found.

`scripts/diagnose.ps1` samples process CPU, RAM, I/O, total page faults, system commit and page reads, plus system-wide NVIDIA utilization and dedicated-memory use when available. It leaves rendered/displayed/generated FPS blank because those counters require separate frame presentation instrumentation. `scripts/analyze-runtime-log.ps1` extracts base-present FPS and frame-time windows from the engine log. The diagnostic files use UTC timestamps so scenario samples and log windows can be aligned. Total page faults are not hard faults; system page reads are not attributable to the game. NVIDIA usage is system-wide, not a DXGI budget.

Example, with the original launcher already running:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\diagnose.ps1 -Scenario car -DurationSeconds 120
powershell -ExecutionPolicy Bypass -File .\scripts\analyze-runtime-log.ps1
```

Keep the current 1440p, DLSS Quality, FG x2 and graphics settings for ordinary play. Temporarily disable FG only for repeatable A/B engineering runs, and restore it afterward. The candidate build has not been installed over the working launcher or game.

## Request to the Leila author

> I am developing a GPL-compatible Leila fork from your public repository. Your `engine/BASE` pins `VIctory-NVIDIA` commit `9300875049fe674708747f12e1a5939344906de7`, but its upstream URL currently returns a DMCA takedown. Could you identify an authorized source or provide a lawful source release of that exact base commit, including its license and build dependencies, and clarify whether distributing a derived runtime built from it is permitted? I will not redistribute game files, proprietary shader blobs, or third-party SDK binaries in the source repository.
