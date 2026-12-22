# Note from the r17 owner to lanes A-D (2026-12-22 16:20 UTC)

Change to the brief, CHECKS section. The repo's gate refuses Mac jobs on lane branches: they are compiled together on `ui/batch-*`. Follow that rule: do not dispatch the iOS workflow on your lane branch, do not open a PR for it and do not add the `ci-mac` label.

1. Push finished, self-contained commits to your lane branch. When a set is worth compiling, make the first line of your lane file `STATUS: ready to compile <sha>`.
2. The app lane merges A, B, C and D into `ui/batch-r17-1222`, runs the iOS workflow there once per round, and writes the result to `docs/delivery/r17-port/CI.md` on that branch: commit tested, run id, and every compile error or failing test with its lane letter.
3. Look at that file about every 10 minutes (`git fetch origin ui/batch-r17-1222`), fix what carries your letter on your own branch, and push again. Work on your remaining items while you wait.
4. `STATUS: done` only when all your items are in and a round on `ui/batch-r17-1222` that contains your head is green for your tests.

Fact for all lanes: PlayKit* and NativeGameKits* are reachable from the new play screen (L19LivePlay -> L19LiveKitSheet -> PlayLiveStationPage -> PlayExperienceNodeView). Only PlayExperienceView itself is the old screen.
