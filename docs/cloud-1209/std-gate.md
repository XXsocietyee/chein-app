# Lane std-gate — read docs/cloud-1209/std-common.md first
Build `tools/check_v3_standard.py` (+ baseline JSON, ratchet like the other gates; wire it into `tools/check_design_consistency.py` or the v3 required-gate list in the design doc §9) that scans player App/ files (same exclusions as check_design_consistency) and counts:
1. pop-ups not using one of the 5 tier components / CYFloatingCard (raw `.sheet` without detents+grabber helper, `.fullScreenCover` not via .cyFullScreenGlassCover, custom dimmed overlays, hand-drawn ✕ / `xmark` close buttons inside sheets);
2. switching pop-ups (TabView/Picker(.segmented)/step state inside a sheet) not using CYFloatingCard;
3. screens with more than one primary (white) button style; buttons not using the CY button styles; text links not #0A84FF token;
4. `Form {` without the grouped-dark-card style; Toggle tinted non-native;
5. photo cards with overlaid titles lacking CYProgressiveCardBlur;
6. player roots lacking the dark scheme.
Record today's counts as the baseline (the three std-* lanes are lowering them in parallel — rebase your baseline numbers last). Add unit tests for the scanner (python unittest). Branch `cloud/1209-std-gate`.
