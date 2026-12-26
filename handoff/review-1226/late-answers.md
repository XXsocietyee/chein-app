# Batch 32 review: order and timing of answers (late answers, paging, cancelled reads)

Commit read: 915faa21f8a1f10d139b1ccd22d7ddc74d08c8b8 (head of ui/batch-1222-b32)

Reading job only. No app file changed. Findings are listed only when both ends were read (the page and the adapter or service that answers). Code under `#if DEBUG` and pages closed in 1.0 are left out; every row names a tap path from a tab.

Status: in progress. Module groups are added as they are finished.

## Findings

| # | Page | Tap path | File:line | Steps | What the player sees | Smallest repair | Sev | Sure |
|---|------|----------|-----------|-------|----------------------|-----------------|-----|------|

## Not finished

(filled at the end)
