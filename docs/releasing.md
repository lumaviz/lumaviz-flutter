# Releasing

How a version of the Lumaviz packages goes from `main` to pub.dev.

## 1. The release PR

- Bump `version:` in each package that changes, and every `lumaviz_*` constraint on it (packages, `example/` apps, `apps/gallery`, `apps/bench`).
- Turn the CHANGELOG's top heading into the version, `## 0.1.1`, and read the entries as a user would: what the package does, not how it got there.
- Run `dart pub publish --dry-run` in each package. It must report no warnings.
- Run `dart pub global run pana --no-warning packages/<package>` for each package. Anything under 160/160 is a release blocker.
- Merge with the usual checks.

## 2. The full matrix

Pushing to `main` runs the full matrix: Linux, macOS and Windows on the minimum and latest Flutter. Tag only once every leg of that run has passed on the release commit. A leg GitHub cancels for want of a runner is not a failure; re-run it:

```sh
gh run rerun <run-id> --failed --repo lumaviz/lumaviz-flutter
```

## 3. Tag

```sh
git tag -a v0.1.1 -m "Lumaviz 0.1.1" <release-commit>
git push origin v0.1.1
```

One tag covers every package released from that commit.

## 4. Publish

Publish from a clean checkout of the tag, `lumaviz_core` first, since the others depend on the version just released:

```sh
cd packages/lumaviz_core && dart pub publish
cd ../lumaviz_charts && dart pub publish
cd ../lumaviz_gauges && dart pub publish
cd ../lumaviz_material && dart pub publish
cd ../lumaviz_cupertino && dart pub publish
```

Skip a package whose version didn't change. `lumaviz_grid` stays `publish_to: none` until its own 0.1.0.

## 5. After

- Create a GitHub release from the tag, with each package's CHANGELOG section.
- Check each package's score on pub.dev once it has been analysed.
