# O10 (wave-1224) — club loop, director desk live, merchant invitations

Lane O10 · native branch `ui/pg-o10-1224` (PR into `ui/preview-1220`) · HTML proposal `proto/review-o10-1224`
(PR into `proto/studio-1221`, page `review-o10-club-loop`). TEST backend only.

## Flow (one continuous path from a share link)

| # | Step | Page | States covered | Rule (native, unit-tested) |
|---|---|---|---|---|
| 1 | Shared activity card | `club-event` | normal · going · full · **closed** (new, review) · ended · cancelled · error | `L08EventLink` parses `chein://club-event?club=&event=` and `https://<host>/e/<event>?club=`; opens the card only |
| 2 | Registration | `club-event` → checkout | open(n left) · full · closed · already registered · ended · cancelled | `L08SignUp.evaluate` (cancelled > ended > registered > closed > full); `L08Registration` registers once (double tap) |
| 3 | Arrival check-in | `meetup-checkin` | near · far (wrong place, metres to go) · early · no-location · duplicate · wrong code · not registered · ended | `L08ArrivalLedger` one check-in per session; vague GPS fix can't prove arrival; scanned code must be this session's |
| 4 | Stamp earned | stamp cover | earned once · not on duplicate | `L08StampBook.earn` only after `.checkedIn`, once per session |
| 5 | Buddy team (搭子队) | `pickup-teams` | join · full · already in · on another team · needs ID · needs ticket · **left** · disbanded (lead left) · game ended | `L10BuddyBoard` (2–5 seats, one team per session, leave keeps ticket, lead leave disbands) |

常客 / Local Legend is cut (owner 12-19). Removed the remaining club entries: the CRM tag placeholder
("例如：常客" → "例如：夜场"), the 常客 special case in the tag remove label, and the sample tag. Kept on purpose:
回头客 (merchant CRM repeat-customer filter, approved page), 熟客 (passport district tier) and the City Monopoly
"regular half rent" game rule (App/CityKit, not a club mechanic) — the owner can cut those separately.

## Director desk (导演台)

- **Live status:** `LiveBoardScreen` polls every 15 s and on refresh; overlapping replies are now sequenced
  (`L09BoardSequencer`) so a slow older reply never overwrites a newer board. `L09BoardDiff` computes one change per
  team (state → progress → issue, joined / gone) and VoiceOver announces it.
- **Merchant invitations:** `L09InviteBook` — invite → accept / decline / expire, revoke by the director while
  pending, re-invite after revoke / decline / expiry; two merchants can't both take a stop; every step is appended to
  an audit trail (actor, action, time, note). The 商家 sheet's 撤回 now goes through it; the 邀请记录 section is NOT built natively until the owner approves #595.
- **Permissions:** `L09DeskAccess.canDirect` — only owner or an admin preset holding 导演台. A guide recommendation
  (`guideRecommended`) or guide certificate never grants it, nor inviting / revoking merchants.
- **Publishing:** `L08PublishRights` — club publishing (role 发布 permission) and personal author qualification are
  separate; neither implies the other; a guide certificate grants neither.

## Backend checklist (TEST environment first)

- [ ] `GET club event card` by event id, public (no login) for share links: title, cover, club, time, place,
      capacity, taken, sign-up deadline, status (open / full / closed / ended / cancelled), viewer's registration.
- [ ] Sign-up deadline field distinct from start time (needed for **closed**).
- [ ] Idempotent registration: `POST register` with client idempotency key; second call returns the existing
      registration (`alreadyRegistered`), never a duplicate order.
- [ ] Player check-in write: `POST event/{id}/checkin` with `{lat, lng, accuracy, code?}`; server re-checks radius,
      window, registration and session code; returns `checkedIn | duplicate(firstAt) | wrongPlace(metres) | tooEarly |
      ended | notRegistered | wrongCode`. Unique (player, session) constraint.
- [ ] Stamp grant on first check-in only (same transaction as the check-in row); returns stamp id + visit count.
- [ ] Per-session rotating check-in code for the on-site QR (director's 团码), so a code from another session fails.
- [ ] Buddy teams: `join / leave / disband` writes on nearby teams with one-team-per-session constraint, seat limit
      2–5, ID-verification and ticket checks server-side; leave keeps the ticket; auto-dissolve at session end;
      member notification on disband. (`leaveTeam(id:)` exists for owned teams; pickup leave has no live write yet.)
- [ ] Director live projection (`api/game/session/view?perspective=CLUB`): add a monotonically increasing
      `version` / `updatedAt` per team and per board so the client can drop stale replies server-side too; optional
      SSE / WebSocket push instead of the 15 s poll.
- [ ] Merchant invitation API: `invite(stop, merchant, replyBy)`, `revoke(inviteId, reason)`,
      `answer(inviteId, accept)` (merchant side), server-side expiry job; illegal transitions → 409.
- [ ] Invitation audit trail endpoint: append-only rows (actor id + role, action, time, note), readable by the club
      owner / director and the invited merchant for its own rows.
- [ ] Permission model: director desk and merchant invites gated on club role grant only; guide recommendation is
      a profile attribute with no role effect (add a server test).
- [ ] Club publish (role permission) vs personal author qualification (creator review) as separate checks on
      `publish-topic` / template publish.
- [ ] Remove any remaining Local Legend (常客) fields / jobs from the club and station APIs.

## Not done here (needs the owner / other lanes)

- `closed` on `club-event`, the check-in result states, the pickup `left` state and the 邀请记录 section are new
  visible states → HTML proposal `review-o10-club-loop`; native states are added to the catalogs after approval.
- `activity-detail` (L11) has no sign-up-closed state either; same proposal.
