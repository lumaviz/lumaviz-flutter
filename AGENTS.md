# Instructions for AI coding agents

Lumaviz is a BSD-3 Flutter component suite (charts, data grid, gauges) built for large datasets. Read [CONTRIBUTING.md](CONTRIBUTING.md); these are the rules agents get wrong most often.

## Commands

```sh
dart pub get                          # at the repo root; resolves the whole workspace
dart format .
dart run melos run analyze
dart run melos run test
dart run melos run check:widgets-only
dart run melos run check:public-names
dart run melos run check:snippets      # Dart snippets in the READMEs and the site
```

Run all of them before saying a change is done.

## Rules

- **Never import Material or Cupertino** (`package:flutter/material.dart`, `package:flutter/cupertino.dart`, `material_ui`, `cupertino_ui`) in `lumaviz_core`, `lumaviz_charts`, `lumaviz_grid` or `lumaviz_gauges`. Use `package:flutter/widgets.dart`. Only the two adapter packages may use them.
- **No new dependencies** without an accepted RFC. Allowed today: Flutter, `meta`, `collection`.
- **Clean room.** Never reproduce Syncfusion code, docs text, demos or API names, even from memory. Design from first principles.
- **No widget per data point.** Charts and gauges paint in render objects; keep grid cells cheap.
- **No public type name in two packages.** Apps import several Lumaviz packages at once, so `LvMarkerShape` in both charts and gauges would be an ambiguous import. CI runs `tool/check_public_names.sh`.
- **Public API needs doc comments** (`public_member_api_docs` is on) and tests.
- **Don't add a commit trailer naming an AI tool.** The human contributor signs off (`git commit -s`) and discloses AI help in the pull request description.
- **Spikes** in `spikes/` are standalone apps outside the workspace. Don't import them from packages.

## Layout

- `packages/lumaviz_core`: scales, data sources, theme tokens, behaviours
- `packages/lumaviz_charts`, `lumaviz_grid`, `lumaviz_gauges`: components (depend on core only)
- `packages/lumaviz_material`, `lumaviz_cupertino`: design-system adapters
- `apps/gallery/lib/samples`: one file per sample; the demo app, the docs and their pictures all come from it ([how to add one](apps/gallery/README.md#samples))
- `website/`: the docs site. `hooks.py` builds its samples and option tables from the source, so doc comments show up there
- `docs/plan.md`, `docs/adr/`, `rfcs/`: decisions and proposals
