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

Tag the release commit twice over: one tag for the release as a whole, which the GitHub release uses, and one tag per package whose version changed, which publishes it.

```sh
git tag -a v0.1.3 -m "Lumaviz 0.1.3" <release-commit>
tags="lumaviz_core-v0.1.3 lumaviz_material-v0.1.3 lumaviz_cupertino-v0.1.3 lumaviz_grid-v0.1.0"
for t in $tags; do
  git tag -a "$t" -m "${t%-v*} ${t##*-v}" <release-commit>
done
git push origin v0.1.3
for t in $tags; do
  git push origin "$t"
done
```

Each package tag carries that package's own version. Push the tags one at a time: GitHub starts no workflow for tags when more than three are pushed at once, so a single push of them all would publish nothing.

Leave out the tag of a package whose version didn't change.

## 4. Publish

Pushing a package tag runs the [Publish workflow](../.github/workflows/publish.yml), which publishes that package from the tagged commit:

- It checks that the tag's version is the one in the package's `pubspec.yaml`, and stops if that version is already on pub.dev.
- It waits, up to 20 minutes, until the Lumaviz packages it depends on are on pub.dev at the versions in that commit. Tags pushed together therefore publish `lumaviz_core` first and the others after it.
- It runs `dart pub publish --dry-run`, then publishes. pub.dev checks the job's GitHub OIDC token, so no secret is stored anywhere.

pub.dev accepts these publishes only from a tag push in `lumaviz/lumaviz-flutter`, in the `pub.dev` environment, with a tag that matches the package's pattern. Each package's Admin page on pub.dev sets this up under **Automated publishing**:

| Setting | Value |
| --- | --- |
| Enable publishing from GitHub Actions | On |
| Repository | `lumaviz/lumaviz-flutter` |
| Tag pattern | `<package>-v{{version}}`, such as `lumaviz_core-v{{version}}` |
| Require GitHub Actions environment | On, `pub.dev` |

The `pub.dev` environment in the repository's settings can require a maintainer to approve each publish, and can limit deployments to tags matching `lumaviz_*-v*`.

### By hand

If the workflow can't run, publish from a clean checkout of the release tag, `lumaviz_core` first, since the others depend on the version just released:

```sh
git checkout v0.1.2
cd packages/lumaviz_core && dart pub publish
cd ../lumaviz_charts && dart pub publish
cd ../lumaviz_grid && dart pub publish
cd ../lumaviz_gauges && dart pub publish
cd ../lumaviz_material && dart pub publish
cd ../lumaviz_cupertino && dart pub publish
```

Skip a package whose version didn't change. A first upload of a new package must be by hand: automated publishing is set up on a package that exists. Push its tag after that upload, and the Publish run finds the version on pub.dev and stops; then set up its Automated publishing. pub.dev also creates at most four new packages in two minutes, and twelve a day, per account.

## 5. After

- Check that each Publish run passed, under Actions.
- Create a GitHub release from the release tag (`v0.1.2`), with each package's CHANGELOG section.
- Check each package's score on pub.dev once it has been analysed.
