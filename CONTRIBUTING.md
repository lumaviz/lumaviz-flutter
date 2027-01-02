# Contributing to Lumaviz

Thanks for helping. This page covers how to set up, the rules every change follows, and how a pull request gets merged. Be kind: the [Code of Conduct](https://github.com/lumaviz/.github/blob/main/CODE_OF_CONDUCT.md) applies everywhere.

## Set up

1. Install Flutter 3.47 or newer.
2. Fork and clone the repo, then run `dart pub get` at the root. That resolves every package in the workspace.
3. Check everything works: `dart run melos run analyze` and `dart run melos run test`.

`apps/gallery/test/goldens_test.dart` compares pictures of every component with the images in `goldens/`. After a change that is meant to look different, run `flutter test --update-goldens test/goldens_test.dart` in `apps/gallery`, look at each changed image, and commit them. CI also checks coverage: at least 90% of the lines of `lumaviz_core`, and 80% of the other packages' (`dart run melos run test:coverage`, then `sh tool/check_coverage.sh`).

## Before you start

- **Small fixes:** open a pull request directly.
- **Anything bigger:** open an issue or a Discussion first, so nobody builds something that can't be merged.
- **An RFC is required** for a new component, any change to `lumaviz_core`'s public API, and any new dependency. See [rfcs/README.md](rfcs/README.md).
- v1 scope is fixed in the [plan](docs/plan.md). Additions go through an RFC.
- Look for `good first issue` labels. Gauges is a deliberate on-ramp.

## Design rules

Every package follows these. Reviewers check them.

1. **Widgets layer only.** Component packages import `package:flutter/widgets.dart`, never Material or Cupertino ([ADR-0001](docs/adr/0001-widgets-layer-only.md)). CI enforces it. Design-system code lives only in `lumaviz_material` and `lumaviz_cupertino`.
2. **Headless logic, thin widgets.** Scales, layout maths, sort, filter and group live in pure Dart, testable without a widget tree.
3. **Render objects on hot paths.** Charts and gauges paint through custom render boxes. No widget per data point, ever.
4. **No state-management dependency.** State lives in controllers (`ChangeNotifier` / `ValueListenable`).
5. **Near-zero dependencies.** Only `meta` and `collection`. Formatting goes through an interface, so `intl` stays optional.
6. **Every visual is replaceable** through a builder or painter slot. Prefer a slot to yet another style property.
7. **Accessibility and i18n are acceptance criteria.** Semantics, keyboard navigation, RTL and text scaling must work before a feature counts as done.
8. **No code generation for users.**
9. **Measure before merge.** A change to a hot path includes benchmark numbers. A regression above 10% blocks the merge.

## Clean-room rules

Lumaviz is an independent alternative to commercial component suites. One copied file could poison the whole project.

- Never copy, translate or paraphrase Syncfusion source code, documentation text, demo code or images.
- Public facts are fine as requirements: feature lists, observed behaviour, and package metadata such as pubspecs.
- Design our own API. A migration guide maps concepts; we don't clone APIs.
- No "Syncfusion", "Sf" prefix or their product names in package or class names.
- These rules apply to AI-generated code too.

## Sign your commits (DCO)

Every commit needs a `Signed-off-by` line, which certifies the [Developer Certificate of Origin](https://developercertificate.org/): you wrote the change, or otherwise have the right to submit it under the project's licence.

```sh
git commit -s -m "feat(grid): add frozen columns"
```

Forgot? `git commit --amend -s` fixes the last commit, and `git rebase --signoff main` fixes a branch. CI checks every commit in a pull request.

## AI-assisted contributions

AI tools are allowed, with disclosure:

- Tick the AI box in the pull request template and say which tool helped with what.
- You must understand every line you submit and be able to answer for it in review.
- The clean-room rules apply to AI output. If a tool produces code that looks like a known commercial product's, don't submit it.
- AI tools don't sign off commits; you do, and the DCO is your statement.

Agents working in this repo should read [AGENTS.md](AGENTS.md).

## Commit messages

Use [Conventional Commits](https://www.conventionalcommits.org/) with the package as the scope, such as `fix(charts): ...` or `feat(core)!: ...` for a breaking change. Versions and changelogs are generated from them.

## Pull requests

- Keep them focused: one change per pull request.
- CI must pass: format, analysis, the widgets-only and public-name checks, tests and the sign-off check.
- `CODEOWNERS` requests a review automatically.
- Maintainers merge. Squash merging keeps your sign-off in the commit message.

## Releases

Maintainers release from `main` as [docs/releasing.md](docs/releasing.md) describes: a release PR, then tags, which publish each package to pub.dev from GitHub Actions. A new component or feature comes with a sample: see [the demo app](apps/gallery/README.md#samples). A change that users will notice adds a line to its package's CHANGELOG, under the top heading.
