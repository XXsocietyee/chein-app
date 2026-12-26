"""QA-1226 B: a write the server refuses inside HTTP 200 must not be held as 'result unknown'.

The backend answers most refusals with HTTP 200 and a body code other than 200 (GlobalExceptionHandler,
ServiceException / RuntimeException -> AjaxResult.error -> code 500; ErrorEnvelopeResponseAdvice adds
`errorCode`: BUSINESS_REJECTED, SOLD_OUT, ... for a refusal, INTERNAL_ERROR / UPSTREAM_UNAVAILABLE for a fault).
QA-523 (PR #1310) and docs/qa/qa-1226-server-answers.md: an owner that turns every failure into an
outcome-unknown lock keeps the player from sending, signing up or cancelling again.

Discovery (static, reads files only, calls no server):
  * state owners: Release Swift files named `*Coordinator.swift` or `*Flow.swift` under App, Core and
    CheinUI/Sources, without Fixture / Synthetic / Sample / Simulator / Preview / Mock / Stub in the name;
    code inside `#if DEBUG` is skipped;
  * a lock site: a `catch` block that sets an outcome-unknown lock (`.outcomeUnknown` or `...OutcomeUnknown = true`),
    keyed by file and the enclosing `func`;
  * a site passes when its catch block, its catch pattern, or an earlier catch clause of the same `do` statement
    separates a body refusal in general: `isServerAnswer`, `errorCode`, `BUSINESS_REJECTED`, `isDefiniteRefusal`,
    `isBodyRefusal`, a `catch <Error>.rejected(...)` clause, or a typed `catch ... as <RefusalType>` without a
    `where` restriction. A list of codes
    (`[400,401,403,404].contains(code)`) or a 409-only check is not a general branch: QA-523 was exactly that.

Every other site must be in ALLOW (checked, reason given), KNOWN_OPEN (a finding of the reports, still open),
OUT_OF_SCOPE (not read by rule: merchant, payment) or UNCHECKED (found, not yet read; empty since QA-1226 F,
docs/qa/qa-1226-server-answers-2.md). The lists may only get shorter: an entry that no longer matches a site fails
the test, so remove it when the code changes.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DIRS = ("App", "Core", "CheinUI/Sources")
OWNER = re.compile(r"(Coordinator|Flow)\.swift$")
SKIP = re.compile(r"(Fixture|Synthetic|Sample|Simulat|Preview|Mock|Stub)", re.I)
LOCK = re.compile(r"(\.outcomeUnknown\b|[oO]utcomeUnknown\s*=\s*true)")
GENERAL = re.compile(r"(isServerAnswer|errorCode|BUSINESS_REJECTED|isDefiniteRefusal|isBodyRefusal)")
TYPED = re.compile(r"catch\s+let\s+\w+\s+as\s+(\w*(Failure|Refusal|Rejection)\w*)\s*(where\b)?")
# `catch SomeError.rejected(let code, let message)`: the decoded body refusal, whatever its code.
REJECTED_CASE = re.compile(r"catch\s+[A-Z]\w*\.(rejected|refused|business)\b")

# Checked in this audit: the lock is not about a server answer, or the owner already tells a refusal apart.
ALLOW = {
    ("Core/OrderLifecycleCoordinator.swift", "attempt"):
        "reads the local order journal; an unreadable journal is not a server answer and must stay locked",
    ("Core/ParticipantCoordinator.swift", "confirm"):
        "ParticipantService throws ParticipantWriteError.rejected for a body code other than 200; the switch keeps it",
    ("Core/RegistrationUIFlow.swift", "loadWaitlist"):
        "a read; only RegistrationPendingFailure (a local pending journal entry) sets the unknown mark",
    # QA-1226 F (docs/qa/qa-1226-server-answers-2.md, section 2).
    ("Core/ClubActionCoordinator.swift", "confirm"):
        "ClubActionService throws ClubActionWriteError.rejected(code, msg) for body code != 200 and the typed catch "
        "maps it to .rejected and retires the journal; the lock sites are the passed-through outcomeUnknown issue, "
        "a non-typed error and a failed journal retire",
    ("Core/ClubActionCoordinator.swift", "restoreFence"):
        "reads the local admission journal at start; an unreadable journal is not a server answer",
    ("Core/ClubManagementCoordinator.swift", "confirm"):
        "ClubManagementService throws ClubActionWriteError.rejected for body code != 200; the typed catch keeps it",
    ("Core/ClubOperationsCoordinator.swift", "confirm"):
        "ClubOperationsService throws ClubActionWriteError.rejected for body code != 200 and clears its journal; "
        "the typed catch keeps it",
    ("Core/ClubOwnerRefundCoordinator.swift", "prepare"):
        "only ClubOwnerRefundFailure.locked (the local file lock) sets outcomeUnknown here; nothing was sent",
    ("Core/FreeExploreLaunchCoordinator.swift", "finish"):
        "reads the local pending store; reservation dispatch is off in the app (FreeExploreBundleReadHost builds "
        "FreeExploreLaunchService without reservationAllowed, default false)",
    ("Core/FreeExploreLaunchCoordinator.swift", "reserve"):
        "never sends in the app: permitsReservationDispatch is false (FreeExploreLaunchService reservationAllowed "
        "defaults to false and FreeExploreBundleReadHost passes none)",
    ("Core/FreeExploreLaunchCoordinator.swift", "retryOriginalReservation"):
        "same as reserve: permitsReservationDispatch is false in the app, nothing is sent",
    ("Core/IMExpandedCoordinator.swift", "current"):
        "dispatchOrdinaryRead (reviewed mark-read): needs api/im/read-receipt and read-state, which have no backend "
        "controller (ChinaReviewedRouteCapability .missing), so canReviewOrdinaryRead is false and the app uses the "
        "plain markInboxConversationRead",
    ("Core/IMExpandedCoordinator.swift", "recoverFile"):
        "a receipt read (api/im/send-receipt) of an already unknown send; a failed read correctly stays unknown",
    ("Core/IMExpandedCoordinator.swift", "recoverRoute"):
        "a receipt read (api/im/send-receipt) of an already unknown send; a failed read correctly stays unknown",
    ("Core/IMExpandedCoordinator.swift", "recoverStaticLocation"):
        "a receipt read (api/im/send-receipt) of an already unknown send; a failed read correctly stays unknown",
    ("Core/IMExpandedCoordinator.swift", "recoverVideo"):
        "a receipt read (api/im/send-receipt) of an already unknown send; a failed read correctly stays unknown",
    ("Core/IMExpandedCoordinator.swift", "recoverVoice"):
        "a receipt read (api/im/send-receipt) of an already unknown send; a failed read correctly stays unknown",
    ("Core/IMExpandedCoordinator.swift", "retryLegacyUnchanged"):
        "the failed step is readSent (a read of an already unknown send); a failed read correctly stays unknown",
    ("Core/InvoiceLaunchCoordinator.swift", "readback"):
        "a read after the write; the write itself (dispatch) clears its journal for the backend's rollback errorCodes",
    ("Core/MessageActionCoordinator.swift", "retry"):
        "the failed step is readSent (a read of an already unknown send); a failed read correctly stays unknown",
    ("Core/ParticipantCoordinator.swift", "retryOriginalCreate"):
        "re-sends the original requestId of a create that was already lost; the backend replays it "
        "(insertOwnedAddressIdempotent) and the first confirm already treats a refusal as rejected",
    ("Core/TeamMeetingFlow.swift", "submitDurable"):
        "no app TeamMeetingServing exists (TeamReformHooks are nil outside DEBUG fixtures); nothing is sent",
}

# Findings of docs/qa/qa-1226-server-answers.md (F1-F5) and qa-1226-server-answers-2.md (F6 on) still open.
KNOWN_OPEN = {
    ("Core/RegistrationCoordinator.swift", "confirm"):
        "F1: a refused sign-up (body code 500/400/403) becomes outcomeUnknown and locks every sign-up until restart",
    ("Core/OrderLifecycleCoordinator.swift", "confirm"):
        "F2: a refused cancel keeps its file-journal reservation forever; cancel and refund stay blocked",
    ("Core/RegistrationUIFlow.swift", "mutateWaitlist"):
        "F3: a refused waitlist join/cancel (body code 409) reads as 'result unknown', the server sentence is lost",
    ("Core/MessageActionCoordinator.swift", "dispatch"):
        "QA-523: repaired in PR #1310 (isServerAnswer + send-receipt), not merged into this branch yet",
    ("Core/IMExpandedCoordinator.swift", "dispatch"):
        "QA-523: repaired in PR #1310 (isServerAnswer + send-receipt), not merged into this branch yet",
    ("Core/ClubOwnerRefundCoordinator.swift", "confirm"):
        "F6: a refused owner refund (cancel-by-owner, body code 500) keeps both durable file locks for good",
    ("Core/IMExpandedCoordinator.swift", "confirm"):
        "F7: IMConversationStarter.confirm turns a refused im/start into outcomeUnknown (old screen, no caller found)",
    ("Core/NativeChannelTextCoordinator.swift", "dispatch"):
        "F8: a refused channel text (IM_TEXT_REJECTED, body code 500) keeps its journal; no new message in that channel",
    ("Core/NativeChannelNotificationCoordinator.swift", "handle"):
        "F8 (app side only): a body refusal of a notification save reads as outcomeUnknown; backend not traced",
}

# Out of this audit's scope by rule (merchant pages are switched off; payment is skipped). Not a verdict: these
# are the only entries that were not read. They may only get shorter, like the other lists.
OUT_OF_SCOPE = {
    ("Core/MerchantOnboardingCoordinator.swift", "confirm"): "merchant pages are switched off in this release",
    ("Core/RegistrationPayFlow.swift", "submit"): "payment (registration/pay*) is skipped by the audit rules",
}

# Found by the discovery rule and not yet read. Empty after QA-1226 F: a new site must be read and listed above.
UNCHECKED = set()


def debug_ranges(src):
    """Spans of `#if DEBUG` branches (nested #if handled by a stack)."""
    spans, stack = [], []
    for m in re.finditer(r"^[ \t]*#(if|elseif|else|endif)\b(.*)$", src, re.M):
        kind = m.group(1)
        if kind == "if":
            stack.append((m.start(), "DEBUG" in m.group(2) and "!" not in m.group(2)))
        elif kind in ("else", "elseif") and stack:
            start, debug = stack.pop()
            if debug:
                spans.append((start, m.start()))
            stack.append((m.start(), False))
        elif kind == "endif" and stack:
            start, debug = stack.pop()
            if debug:
                spans.append((start, m.end()))
    return spans


def block_end(src, i):
    depth = 1
    while i < len(src) and depth:
        if src[i] == "{":
            depth += 1
        elif src[i] == "}":
            depth -= 1
        i += 1
    return i


def general(text):
    if GENERAL.search(text):
        return True
    if REJECTED_CASE.search(text):
        return True
    return any(m.group(3) is None for m in TYPED.finditer(text))


def lock_sites(src):
    """(enclosing func, handled) for every catch block that sets an outcome-unknown lock."""
    debug = debug_ranges(src)
    funcs = [(m.start(), m.group(1)) for m in re.finditer(r"\bfunc\s+(\w+)", src)]
    for m in re.finditer(r"\}\s*catch\b([^{]*)\{", src):
        if any(a <= m.start() < b for a, b in debug):
            continue
        body = src[m.start():block_end(src, m.end())]
        if not LOCK.search(body):
            continue
        name = next((n for s, n in reversed(funcs) if s < m.start()), "?")
        # Earlier clauses of the same do statement: back to the nearest `do {` in this function.
        start = max([s for s, _ in funcs if s < m.start()] or [0])
        do_at = src.rfind("do {", start, m.start())
        earlier = src[do_at:m.start()] if do_at >= 0 else ""
        clauses = "\n".join(c.group(0) for c in re.finditer(r"catch\b[^{]*\{", earlier))
        yield name, general(body) or general(m.group(0)) or general(clauses)


def scan():
    found = {}
    for folder in DIRS:
        for path in sorted((ROOT / folder).rglob("*.swift")):
            if not OWNER.search(path.name) or SKIP.search(path.name):
                continue
            rel = str(path.relative_to(ROOT))
            for name, handled in lock_sites(path.read_text(encoding="utf-8", errors="replace")):
                key = (rel, name)
                found[key] = found.get(key, True) and handled
    return found


class BodyRefusalWrites(unittest.TestCase):
    """A write owner must tell a refusal in the body apart from a lost answer before it locks."""

    @classmethod
    def setUpClass(cls):
        cls.found = scan()
        cls.open = {k for k, handled in cls.found.items() if not handled}

    def listed(self, key):
        return key in ALLOW or key in KNOWN_OPEN or key in OUT_OF_SCOPE or key in UNCHECKED

    def test_the_discovery_still_finds_the_known_shapes(self):
        # If the scan stops seeing these, the rule broke, not the code.
        self.assertIn(("Core/RegistrationCoordinator.swift", "confirm"), self.found)
        self.assertIn(("Core/OrderLifecycleCoordinator.swift", "confirm"), self.found)

    def test_no_new_lock_site_ignores_a_refusal_in_the_body(self):
        new = sorted(k for k in self.open if not self.listed(k))
        self.assertEqual(new, [], "a write owner turns a body refusal into 'result unknown'; branch on "
                         "MessagingReadFailure.isServerAnswer / the body `errorCode` (BUSINESS_REJECTED) "
                         "before locking, or add a reasoned ALLOW entry")

    def test_known_open_entries_are_still_open(self):
        gone = sorted(k for k in KNOWN_OPEN if k not in self.open)
        self.assertEqual(gone, [], "repaired (or moved): remove these from KNOWN_OPEN and update the report")

    def test_allow_and_unchecked_entries_still_match(self):
        stale = sorted(k for k in ALLOW if k not in self.found)
        stale += sorted(k for k in UNCHECKED if k not in self.open)
        stale += sorted(k for k in OUT_OF_SCOPE if k not in self.open)
        self.assertEqual(stale, [], "no open lock site left there: remove the entry")

    def test_every_entry_has_a_reason(self):
        for key, reason in {**ALLOW, **KNOWN_OPEN, **OUT_OF_SCOPE}.items():
            self.assertGreater(len(reason.strip()), 20, key)

    def test_every_known_open_entry_names_a_finding(self):
        for key, reason in KNOWN_OPEN.items():
            self.assertRegex(reason, r"^(F\d+|QA-\d+)", key)

    def test_no_site_is_left_unread(self):
        # QA-1226 F read every site the first report left open; keep it that way.
        self.assertEqual(sorted(UNCHECKED), [], "read the site and move it to ALLOW, KNOWN_OPEN or OUT_OF_SCOPE")

    def test_lists_do_not_overlap(self):
        lists = [set(ALLOW), set(KNOWN_OPEN), set(OUT_OF_SCOPE), set(UNCHECKED)]
        for i, a in enumerate(lists):
            for b in lists[i + 1:]:
                self.assertEqual(sorted(a & b), [])


if __name__ == "__main__":
    unittest.main()
