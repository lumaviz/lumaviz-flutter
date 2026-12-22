# ADR-0001: Component packages build on the widgets layer only

Status: Accepted · Dec 22, 2026

## Context

Flutter 3.47 moved Material and Cupertino out of the framework into the standalone `material_ui` and `cupertino_ui` packages, and Flutter 3.50 deprecated the built-in `material.dart`. A component suite that imports Material is tied to Material's release cycle and look, and apps using another design system pay for it anyway.

## Decision

`lumaviz_core`, `lumaviz_charts`, `lumaviz_grid` and `lumaviz_gauges` import `package:flutter/widgets.dart` (and lower layers) only. Design-system code lives in two thin adapters, `lumaviz_material` and `lumaviz_cupertino`, which map a Material or Cupertino theme onto Lumaviz theme tokens and never fork a widget.

## Consequences

- A `material_ui` or `cupertino_ui` release can't break chart, grid or gauge code.
- Components draw their own visuals (tooltips, scrollbars, focus rings) from theme tokens rather than reusing Material widgets.
- The adapters declare wide `material_ui` / `cupertino_ui` constraints, and CI tests both ends.
- CI enforces the rule with `tool/check_widgets_only.sh`.
