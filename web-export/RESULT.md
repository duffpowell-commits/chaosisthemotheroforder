# Web export for the itch review page (Brittany, iPhone 11)

- Source head: 8c028cf94f0f76b9c1e24f1116567a1bbb6e2b09 (branch claude/noot-full-44ld7r, PR #49, draft; the round-2 fixed head)
- Zip: chaos-noot-8c028cf-web.zip, 53,898,901 bytes, 10 files, index.html at the zip root
- SHA-256: 1446468e10699810953ee35006c2038e36d4cdabb0aee02b2ff70c28839c5029 (also in SHA256SUMS)
- Engine: Godot 4.8.stable.official.6b1d9928d, template web_nothreads_release (4.8-stable)
- Export settings: the existing "Web" preset (variant/thread_support=false; renderer gl_compatibility on web;
  portrait-rotate head include present). export_presets.cfg, project.godot and web/ are unchanged since 5ebe341.
- Command (as in the CI web job): `godot --headless --path . --export-release "Web" build/web/chaos-8c028cf.html`,
  then index.html copied from it. Import and export exit 0, no errors in either log.
- Pack: chaos-8c028cf.pck 46,475,444 bytes (under the repo's 50,000,000-byte iPhone gate); wasm 32,012,415 bytes.
- Stamp files (generated, not committed): build.txt "8c028cf 2026-12-19 #local-web", build_code.txt 0, repo.txt.
- Smoke check: served locally, opened in headless desktop Chrome (SwiftShader) at 844x390: reached the
  "No One Owns Tomorrow" title screen, no page errors.

Not checked: iPhone Safari / iOS memory, the itch embed, touch input, gameplay past the title screen.
