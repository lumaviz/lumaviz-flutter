# Architecture decision records

An ADR records one decision: the context, what was decided, and what follows from it. ADRs are never edited to change a decision; a new ADR supersedes the old one.

| ADR | Decision | Status |
| --- | --- | --- |
| [0001](0001-widgets-layer-only.md) | Component packages build on the widgets layer only | Accepted |
| [0002](0002-bsd-3-clause.md) | License everything under BSD-3-Clause | Accepted |
| [0003](0003-grid-foundation.md) | Build the DataGrid on our own `TwoDimensionalViewport` | Accepted |
| [0004](0004-missing-values.md) | A value that isn't finite is a missing value | Accepted |

To add one, copy the shape of an existing ADR (Status, Context, Decision, Consequences) into `NNNN-short-title.md` and open a pull request.
