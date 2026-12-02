# ZAYKKO operation state — 2026-12-02

- Branch: `zaykko/performance-foundation`; last engine-patch commit: `35c622da78c780200bd7f273c7719aeb78de2fe6`.
- Operation 03 complete: patches 0034–0035 applied after the original 32 and patch 0033 on clean base `9300875049fe674708747f12e1a5939344906de7`.
- Tests: GPU crate Release, 478 passed, 39 ignored; diagnostic feature `cargo check` passed. Engine and bundled Tauri launcher Release builds passed.
- Candidate: `C:\Users\hazik\Documents\ZAYKKO Runtime\candidates\op03-performance` (manifest SHA-256 inside). Installed runtime is Operation 02 SHA-256 `79c30479bef42bb208d5a5d83d08c07a004fbfa79475708d42cba97fd34d19cc`.
- Rejected: whole-range journal shortcut, 85% clean synthetic workload 0.16 → 0.32 ms; reverted before patches.
- Operation 04 next: correlate latest `game-1796221575.log` with white NPC skin, streaming and input latency; preserve installed runtime and profile.
- No uncommitted engine changes at this checkpoint. No game FPS improvement established.
