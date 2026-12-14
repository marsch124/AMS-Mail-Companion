# AMS Mail Companion
An own mail app for iCloud Mail and Gmail. Mac first; the iPhone follows.
Rules in `Core/` (`swift test --package-path Core`), screens in `App/`. Run `xcodegen generate` to make the Xcode project.
Nothing real lives in this repository: invented people and mail only.

## Releasing (Tools/release.sh)
The App Store Connect key never lives in this repository. Set these before `Tools/release.sh <build> [mac|ios|both]`,
either in the shell or in `Tools/local.env` (ignored by git, one `NAME="value"` per line):
- `ASC_KEY_PATH` — the full path of the `.p8` key file
- `ASC_KEY_ID` — that key's id
- `ASC_PY` — the full path of the `asc.py` helper (it knows the issuer id); `Tools/what_to_test.py` uses it too
