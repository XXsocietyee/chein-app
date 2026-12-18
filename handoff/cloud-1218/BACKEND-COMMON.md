# Cloud backend lanes 12-18 — common rules

Owner (2026-12-18): "Begin backend development; ideally the backend should be fully developed by the time I finalize
the frontend." The frontend is the HTML prototype now under owner review; build the backend that those pages need.

## Repos
- Backend: `XXsocietyee/chengyin` (Java 21, Spring Boot 4.1.1, RuoYi 3.9, MyBatis XML, MySQL 8, Redis, Quartz,
  Aliyun OSS). **Read `AGENTS.md` and `CONTEXT.md` at the repo root first and obey them.** Key rules:
  - Branch `feature/<scope>` from `master`; Chinese commit messages with a type prefix (`feat(护照): …`); never push to
    master; push ≠ deploy; no production access ever.
  - Schema changes only as new files `chengyinhub-admin/sql/migration_YYYYMMDD_<scope>.sql` (use 20261219 + your
    lane scope so parallel lanes never collide); idempotent; never edit or delete old migrations; include a rollback
    note in the file header.
  - Thin controllers under `chengyinhub-admin/.../controller/api/`, services in `chengyinhub-system/.../business/`,
    MyBatis XML; responses via `AjaxResult`/`R`; every write endpoint checks owner/scope (no IDOR); idempotency key
    + unique constraint for anything that grants rewards; reuse existing tables before adding new ones (search first:
    `roam_stamp`, `member_badge`, `member_visited_poi`, `official_event*`, `club_event_series/occurrence`,
    `play_team*`, `cms_topic*`, `cms_topic_content_revision`, `sms_coupon`, `mms_merchant`, verification/核销 tables,
    `biz_event_log`, `audit_task`). New tables only with a one-paragraph justification in your report.
  - Asking first is required for: auth/RBAC/JWT/Redis config changes, new Maven dependencies, cross-module refactors.
    Put such proposals in your report instead of doing them.
  - Tests: unit tests next to existing ones (JUnit), IT where the repo has patterns; the repo CI (GitHub Actions) is the
    only runner — do not try to start MySQL/Redis/Docker yourself. Open a **draft PR** to `master` per feature and
    iterate until CI is green (`gh pr checks`).
- Product/UI reference (read-only): `XXsocietyee/chein-app` HTML prototype branches named in your brief
  (`proto/pages/**`, and `handoff/*-REPORT.md` there). Mini-program for existing behaviour: `chengyinhub-xcx/` in the
  backend repo.

## Every lane delivers
1. `docs/api/<feature>.md` in the backend repo: each endpoint with method, path, auth, request/response JSON
   examples, error codes, idempotency, and which prototype page/state uses it. This is the contract the iOS lanes will
   wire to.
2. Migrations + services + controllers + tests, behind a `sys_config` feature flag `feature.flag.<feature>` defaulting
   to off, exposed through the existing `/api/config/features` response.
3. Region-neutral design (the app launches in China and the US): no WeChat-only assumptions in new APIs (openid
   optional), times in UTC with zone, coordinates stored WGS-84 with a `coord_system` column where you store points.
4. Guardrails: no reward for sharing; collectibles non-tradable (gift at most); no paid random draws; teams ≤ 5
   (backend default 4); location history needs its own consent and delete.
5. Final report `docs/questify-2026/<LANE>-REPORT.md`: endpoints, tables, flags, PR links, CI status, open questions.

Commit and push after every step; don't stop between steps.
