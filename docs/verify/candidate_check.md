# Candidate check (PR #45, Dec 1, 2026)

Emulated browsers (Playwright 1.63), **not real phones**. Driver: `/home/user/verify/vc.js` pattern, steps listed below;
repo scripts: `tools/web_rotate_check.js`, `tools/web_verify.js`, `tools/card_touch_check.gd`, `tools/opening_check.gd`.
Screens: `docs/renders/candidate/`. Build: local Web export of the PR head, served from one origin.

| | iPhone 11 landscape (WebKit) | iPhone 11 upright (WebKit) | Pixel 7 (Chromium) | Desktop 1280 (Chromium, mouse) |
|---|---|---|---|---|
| Title reads No One Owns Tomorrow (screen + tab) | pass | pass | pass | pass |
| NEW RUN plays Two Cuts, state-TV still shows | pass | pass | pass | pass |
| SKIP lands on week 1's desk | pass | pass | pass | pass |
| Fight now → brief → Go closes it | pass | pass | pass | pass |
| Pause button opens the menu | pass | pass | pass | pass |
| Resume returns to the fight | pass | pass | pass | pass |
| Hidden tab pauses (visibilitychange) | pass | pass | pass | pass |
| Page errors | 0 | 0 | 0 | 0 |

**Legacy saves:** a run saved by `main`'s build (week 2) on the same origin shows CONTINUE under the new title and
opens week 2 (WebKit + Chromium). The save stays at `/userfs/godot/app_userdata/Chaos Is the Mother of Order/run.save`.

## Bugs found and fixed during the check
1. **Blank state TV on web.** The opening's broadcast still sat under the export exclude `assets/ui/woodcut/opening_*`,
   so it shipped in neither APK nor web. Copied to `assets/ui/opening/tv_raid.png`; `tools/opening_check.gd` now fails
   when anything the opening loads matches an exclude pattern (seen failing first).
2. **Upright iPhone taps landed unrotated (pre-existing, since Nov 26).** WebKit ignores `defineProperty` on a Touch
   object, so `web/portrait_rotate.js` never remapped touches there: tapping FIGHT NOW upright did nothing. Now the
   getters on `Touch.prototype` are remapped. `tools/web_rotate_check.js`: ROTATE FAIL on `main` in WebKit, ROTATE PASS here.

## Not covered
- Real iPhone 11 Safari, real Android phone, real Safari on macOS. Safari on iOS may differ from WPE WebKit.
- Natural (un-skipped) opening on web: covered headless by `tools/opening_check.gd` (`advance()`), not in a browser.
- Dream and Teodor scenes in the browser: covered headless (`test_dream_reads_the_ledger`, `test_story_joined_scenes`)
  and by engine renders `docs/renders/story/`.
- Independent player feedback: none yet. Blitzo's 7/10 was code-only.
