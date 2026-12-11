# Contributing to OpenRCT2 Touch

OpenRCT2 Touch is an independent iPadOS and macOS fork. Issues and patches that are
specific to the iPad port belong in
[`cjgaspari/OpenRCT2-iOS`](https://github.com/cjgaspari/OpenRCT2-iOS),
not in the upstream OpenRCT2 issue tracker.

## Report an iPad-port issue

Search this fork's issue tracker before filing a report. Include:

- the iPad model and iPadOS version;
- the OpenRCT2 Touch commit or build number;
- whether input used fingers, a mouse/trackpad, or a hardware keyboard;
- exact reproduction steps and the expected and actual behavior;
- a screenshot, screen recording, or crash log when useful; and
- whether the same behavior occurs in desktop upstream OpenRCT2.

Do not upload proprietary RCT/RCT2 assets, installation folders, or saves that
you do not have permission to redistribute. A minimal description or a park
made entirely from redistributable project fixtures is preferred.

## Contribute code to the port

Base port work on a short-lived branch off `research/iphone` (or
`research/mac-liquid-glass` for Mac-only work) and merge it back. Keep
changes focused, preserve upstream file headers and attribution, prefix port
commits with `[touch]`, and run the relevant build loop plus
`./scripts/check-repo-safety.sh` before submitting a pull request to this fork.
Never submit OpenRCT2 Touch changes directly to upstream without first
coordinating with the upstream maintainers.

Changes that are general OpenRCT2 fixes rather than iPad-specific work should
follow the upstream contribution process in the root
[`CONTRIBUTING.md`](../CONTRIBUTING.md) and be proposed to upstream
independently from the Touch port.
