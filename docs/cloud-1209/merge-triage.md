# Lane merge-triage (cloud-1209) — analysis only, no code changes
There are ~170 open PRs into `parity/g11-integrated` (mostly `cursor/*`). The lead merges them with a merge train: batches of ≤6 PRs from one family, a failed batch split in half, PRs with conflicts never enter a batch, stacked PRs wait for their base.

Produce `docs/merge-train/plan-20261209.md` (+ a machine-readable `docs/merge-train/prs-20261209.csv`) on your branch, PR it as a draft.
For every open PR into parity/g11-integrated (`gh pr list --base parity/g11-integrated --state open --limit 300 --json number,title,headRefName,files,createdAt,isDraft`; fetch `gh pr diff N` where needed):
- family (square/chat/report, clubs, profile/mine, orders/tickets/wallet, home/topic/template, play/kits, roam/explore/orientation, publish/editor, settings/misc, design/infra),
- files touched, size, whether it applies cleanly on the base tip (`git apply --check --3way` of its diff on a fresh base checkout),
- overlaps: which other open PRs touch the same files/hunks, and whether they conflict with each other (apply pairwise in proposed order),
- duplicates/superseded (same page aligned twice — keep the newer/more complete, say why),
- copy-only vs structural; any that add Chinese-only strings (would raise check_l10n counts).
Then propose the batch order (≤6 per batch, least-conflicting first, families kept together) and a list of PRs to close.
Do not modify Swift. Note: lanes strings-*, content-gaps, gameplay-pieces, channels are rewriting these files (listed in their briefs on branch cloud/1209-briefs) — flag Cursor PRs that touch those files so the lead merges them FIRST.
