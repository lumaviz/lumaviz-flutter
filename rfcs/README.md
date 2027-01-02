# RFCs

An RFC proposes something big enough that it should be discussed before anyone builds it.

## When you need one

- A new component (package).
- Any change to `lumaviz_core`'s public API.
- A new dependency in any package.
- A change to v1 scope or to governance.

Bug fixes, docs and internal refactors don't need one.

## How it works

1. Copy [0000-template.md](0000-template.md) to `NNNN-short-title.md`, using the next free number.
2. Open a pull request with the RFC, and a Discussion that links to it for broader feedback.
3. After at least 7 days without unresolved objections from a maintainer, it is accepted and merged (lazy consensus, see [GOVERNANCE.md](../GOVERNANCE.md)). A rejected RFC is merged too, marked Rejected, so the reasoning is kept.

## Index

| RFC | Title | Status |
| --- | --- | --- |
| [0001](0001-architecture.md) | Architecture | Accepted |
| [0003](0003-grouped-and-stacked-series.md) | Grouped and stacked bars, and stacked areas | Draft |
| [0002](0002-pie-and-donut-charts.md) | Pie and donut charts | Draft |
