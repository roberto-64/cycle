# Changelog — Cycle

Every upload to the phone bumps `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml` and adds an entry here. Newest first.

## Unreleased
- 2026-11-11: project started. `DESIGN.md` added (locked design: light, flat, serif, Bosco green, dark mode as an option in Settings). No code yet.
- 2026-11-11: added `project.yml` (version 0.1, build 1, bundle id `com.personal.cycle`), the manual Build IPA workflow, `.gitignore` and `README.md`.
- 2026-11-11: first skeleton app (version 0.1, build 1): theme tokens, Home layout with empty state, and a Settings sheet with Tema and Colore principale. Build workflow now runs on every push. Not yet compiled.
- 2026-11-11: fixes after the first phone test: Settings sheet now follows Chiaro/Scuro live; serif is bold (as in the preview); Home header and tiles match the preview (label left, icon right, number 28, order); added Nome in Settings for the greeting. New app icon (split arrow in four pieces, small corner radius, soft baked-in shadow). `DESIGN.md` corrected to match the preview.
- 2026-11-11: data models (Subscription, Payment, Category) and the starting categories with line icons; the app now creates its data store at launch. Icon re-centred. Euros only. Not yet compiled.
- 2026-11-11: add/edit subscription form, subscription list on Home with real totals and renewal progress bars, temporary + button. App icon moved to the weight-balanced position. Not yet compiled.
