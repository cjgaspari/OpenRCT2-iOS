# Upstream sync

This fork tracks [OpenRCT2/OpenRCT2](https://github.com/OpenRCT2/OpenRCT2) and
adds iPhone, iPad and Mac Liquid Glass ports on top. Keep upstream merges cheap
by following the branch model and the "fork-owned files" rule below.

## Branch model

| Branch | Contents | Who writes to it |
| --- | --- | --- |
| `develop` | Pure mirror of `upstream/develop`. GitHub default branch. | Fast-forward from upstream only. Never commit fork work here. |
| `research/iphone` | iPhone/iPad port: portrait, Liquid Glass park chrome, iPhone Duo. | Short-lived `touch/*`, `refactor/*`, `sync/*` branches merged in. |
| `research/mac-liquid-glass` | Everything in `research/iphone` plus the native macOS Liquid Glass UI. | Mac-only branches, plus merges of `research/iphone`. |

Changes flow one way: `develop` → `research/iphone` → `research/mac-liquid-glass`.
Always merge (never rebase) so earlier tags and builds stay reachable. Never
merge `research/mac-liquid-glass` back into `research/iphone`.

Archived experiments are kept as `archive/*` tags, not branches.

## Sync procedure

Run this after each upstream release (or whenever you want new upstream fixes).

```sh
git config rerere.enabled true          # once per clone: reuse conflict resolutions
git fetch upstream && git fetch origin

# 1. Tag the current tips with the upstream version they are based on.
VERSION=0.5.8                            # the upstream version you are about to merge
OLD=$(git describe --tags --match 'v*' --abbrev=0 "$(git merge-base origin/research/iphone upstream/develop)" | sed 's/^v//')
git tag -a "iphone-openrct2-$OLD" origin/research/iphone -m "research/iphone before upstream sync to $VERSION"
git tag -a "mac-liquid-glass-openrct2-$OLD" origin/research/mac-liquid-glass -m "research/mac-liquid-glass before upstream sync to $VERSION"
git push origin "iphone-openrct2-$OLD" "mac-liquid-glass-openrct2-$OLD"

# 2. Fast-forward the mirror.
git push origin upstream/develop:refs/heads/develop     # must be a fast-forward

# 3. iPhone first.
git switch -c "sync/iphone-openrct2-$VERSION" origin/research/iphone
git merge --no-ff origin/develop
#    resolve, build, verify (see below), then merge into research/iphone

# 4. Then Mac, on top of the updated iPhone branch.
git switch -c "sync/mac-openrct2-$VERSION" origin/research/mac-liquid-glass
git merge --no-ff origin/research/iphone
#    resolve, build, verify, then merge into research/mac-liquid-glass
```

Verification before merging each sync branch:

- iPhone: `./scripts/run-macos-headless.sh`, then `./scripts/build-ios.sh sim`
  and `./scripts/run-ios-sim.sh verify all`.
- Mac: `./scripts/run-macos-headless.sh`, `./scripts/build-macos.sh`, then
  launch the Glass app briefly (`./scripts/run-macos.sh`).

To roll back a bad sync, branch from the `*-openrct2-<old version>` tag.

## Fork-owned files rule

Conflicts only happen in upstream files the fork edits. Keep that set small:

- Put fork logic in new files: `ios/**`, `macos/**`, `cmake/touch/**`,
  `docs/touch/**`, `.github/README.md`, `.github/CONTRIBUTING.md`,
  `src/openrct2-ui/interface/MobileChromePolicy.{h,cpp}`,
  `src/openrct2/interface/WindowLayoutPolicy.cpp`.
- Leave `readme.md`, `CONTRIBUTING.md`, issue templates and upstream workflows
  byte-identical. The fork's GitHub landing page is `.github/README.md`, which
  GitHub shows in preference to the root `readme.md`.
- Do not add `#if TARGET_OS_*` blocks to individual window files. Suppressing or
  replacing a desktop window goes through `MobileChromePolicy`, which the
  window manager consults once in `OpenWindow` / `openView`
  (`IsWindowClassSuppressed`, `IsWindowViewSuppressed`).
- Platform CMake goes in `ios/cmake/` (and `macos/cmake/`), pulled in by the
  two `include()` hooks in `src/openrct2-ui/CMakeLists.txt`.
- When an upstream file must change, make it a one-line call into a fork file
  rather than inline logic.

Check the footprint after a sync:

```sh
BASE=$(git merge-base HEAD origin/develop)
git diff --stat "$BASE"..HEAD --diff-filter=M | tail -1   # upstream files the fork edits
```
