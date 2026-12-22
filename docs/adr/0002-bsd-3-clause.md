# ADR-0002: License everything under BSD-3-Clause

Status: Accepted · Dec 22, 2026

## Context

Lumaviz exists to be freely shippable, forkable and tunable, with none of the revenue or headcount limits of commercial suites. The licence has to be one that enterprise legal teams already approve.

| Option | Verdict |
| --- | --- |
| BSD-3-Clause | Same as Flutter and `flutter/packages`; widely pre-approved |
| MIT | Almost identical in practice |
| Apache-2.0 | Adds a patent grant, but is less common in the Flutter ecosystem |
| GPL / LGPL | Blocks adoption in closed-source apps |

## Decision

Every package and the repository use BSD-3-Clause, with the copyright line `Copyright (c) 2026, Uvesh Menpur`. Contributors keep the copyright in their own work and license it under the same terms by signing off their commits (DCO).

## Consequences

- No contributor licence agreement; the DCO sign-off is the only requirement.
- Each package carries its own `LICENSE` file, as pub.dev requires.
- Code borrowed from other BSD-3 projects, such as Flutter's `two_dimensional_scrollables`, keeps its original copyright notice.
- CI will check the licence of every new dependency.
