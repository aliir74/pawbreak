# Repository checks

Run `make check` (or `bash .github/check.sh`) from the repository root. The same script runs on pull requests and pushes to main. You need macOS 14.2 or later, Xcode 26.6 or later and Python 3. CI pins macOS 26 and Xcode 26.6.

- **Format:** `swift-format lint --strict` on every tracked Swift file.
- **Compiler:** the app, the icon tool and the tests build for macOS 13 with warnings as errors.
- **Build:** the release app is bundled, signed locally and verified. Nothing is installed or opened.
- **Tests:** the shipping sources compile unchanged, `main.swift` included.
- **Coverage:** 100% of lines, functions and regions in every tracked file under `Sources` and `scripts`. A file missing from the data fails the check. There are no exclusions.

Swift does not report branch coverage. Regions are the closest measure it has. They count each arm of an `if`, `guard`, `switch`, ternary, `&&` and `??`, but not every combination of conditions.

Tests keep windows off the screen, answer alerts themselves and use their own settings. Reminders and push requests go to stand-ins, so no permission or network is needed. The live camera, microphone and power probes only read, and the tests do not check their answers because those depend on the Mac.
