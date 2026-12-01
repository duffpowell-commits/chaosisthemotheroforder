# PR #41 web check (Dec 1, 2026)

**Build checked:** PR #41 head `1e7a66c01c11bed3e3dd0e10115a40966942a28d`, exported locally with Godot 4.7.2-stable
(Web preset, no-threads template), served from `build/web`.
**Devices:** Playwright 1.63 emulation. **Not a real phone.** iPhone 11 Safari = WebKit 2359 with the
`iPhone 11` / `iPhone 11 landscape` profiles (touch, DPR 2). Android = Chromium, `Pixel 7 landscape`. Desktop =
Chromium 1280x720 with a mouse. Driver: `tools/web_verify.js`. Screens: `docs/renders/web/verify_pr41/`.

## Godot checks on the same commit
| Check | Result |
|---|---|
| `tools/test.sh` | `61 passed, 0 failed`, `TESTS PASS` |
| `tools/card_touch_check.gd` | 14/14 ok, `CARD TOUCH PASS` |
| `tools/qol_check.gd` | `QOL PASS` |
| `tools/sound_check.gd` | `SOUND PASS` |
| CI on PR #41 (runs 46537360204/292/304) | success; `fresh-eyes` still pending |

## Results
| Area | iPhone 11 (WebKit) | Android (Pixel 7) | Desktop |
|---|---|---|---|
| Loads, title readable | pass (landscape + upright, auto-rotated) | pass | pass |
| Fight now → brief | pass | pass | pass |
| Go closes brief (one tap) | **pass** (03 → 04) | pass (12 → 13) | pass (click) |
| Goal reopens brief, Go closes again | pass (05) | not run | not run |
| Map taps after the card | normal moves | normal moves (taps 3 s+ later, outside the guard) | normal |
| Settings sheet opens, DONE closes | pass (07) | not run | not run |
| Desk → End week → report → next week | pass (08, 09), 3 weeks in a row | not run | not run |
| Action picker readable, CLOSE visible | pass (10) | not run | not run |
| Dialogue readable | pass at iPhone scale (11, engine render scaled to 646x364 CSS px; the run needs Teodor met, not reached by touch here) | | |
| Safe area | Safe: viewport has no `viewport-fit=cover`, so Safari keeps the page out of the notch; the 16:9 game is pillarboxed inside 800x364 anyway | | |

## Findings (not fixed here; PR #41 is not changed)
1. **No way to pause mid-fight on web.** The pause menu (Settings, Quit to title, Report a bug) only opens on
   Android back or app focus-out. iPhone Safari has neither: a canvas blur, a window blur and a hidden-tab
   `visibilitychange` all left the fight running (06), and desktop Escape does nothing (15). Pre-existing, not from #41.
   Fix idea for Duff's OK: a small ☰ button in the fight's top bar that calls `_set_paused(true)`.
2. **Leaving the tab doesn't save a run fight on web** (same cause). Turn-start saves still happen. Pre-existing.
3. **Small text at phone scale.** The 1280x720 canvas runs at ~0.5x on an iPhone 11 in landscape, so 20 px game
   text is ~10 pt: the brief body (~11 pt) and desk card lines ("Support: ?/100…", ~8 pt) are below Apple's 11 pt
   floor. TEXT SIZE LARGE exists; worth checking it reaches the brief.
4. **Settings sheet doesn't close on a tap outside it** (DONE only). Fine, but unlike the brief.
5. **WebKit logs 16 WebGL `glBlitFramebuffer` errors on load** (same-image read/write). No visible effect in
   emulation. One of PR #41's "unverified on a real device" suspects (context trouble) is worth watching here.
6. Label overlap on the fight map: guard tags cover "UPLOAD HERE 0/2"; Mara's tag covers "EXIT (after the upload)".

## Still not verified
- A real iPhone 11 in Safari (Duff's bug was never reproduced in emulation; see PR #41).
- Resting-thumb touch in the browser (WPE WebKit has no `Touch` constructor; the Godot check covers it).
- Android Chrome on a real phone; desktop Safari.

## Preview
Nothing published (Pages only deploys from main). PR #41's CI web build is a download, not a playable link:
run 46537360304, artifact `web-fdab0168…` (7 days). A tappable preview link needs a publish, which this task rules out.
