# Web export for itch review page (Brittany, iPhone 11)

- Head exported: 5ebe3417ca0e83fce765f27be0a5f4ac4fde0f49 (branch claude/noot-full-44ld7r, PR #49, draft)
- Engine: Godot 4.8.stable.official.6b1d9928d, templates web_nothreads_release (4.8-stable)
- Preset used: existing "Web" preset in export_presets.cfg (thread_support=false, gl_compatibility on web, portrait-rotate head_include). No preset change.
- Command (same as .github/workflows/build.yml web job): `godot --headless --path . --export-release "Web" build/web/chaos-5ebe341.html`, then `index.html` copied from it.
- Stamp files (untracked, generated as in CI): build.txt = "5ebe341 2026-12-19 #local-web", build_code.txt = 0 (in-app updater is a no-op on web), repo.txt.
- Zip: chaos-noot-5ebe341-web.zip, 53,898,416 bytes, 10 files, index.html at zip root. SHA-256 in SHA256SUMS.
- Pack: chaos-5ebe341.pck 46,474,548 bytes (under the repo's 50,000,000-byte iPhone gate); wasm 32,012,415 bytes.
- Import and export: exit 0, no errors in the export log.
- Smoke check: served locally and opened in headless desktop Chrome (SwiftShader WebGL2) at 844x390; reached the "No One Owns Tomorrow" title screen after 45 s, no page errors.

Not checked: iPhone Safari / iOS memory behaviour, the itch embed itself, touch input, gameplay past the title screen, tests/autoplay at this head.
