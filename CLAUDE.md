# SMTP

An iOS app that times public transport in Seoul and Gyeonggi. `docs/vision.md` has the goals, decisions and data sources; keep it up to date.

- **When the user states a problem and proposes options, use the `weigh-ideas` skill** and wait for their choice before changing code.
- Keep it simple, as in the `reduce-complexity` skill: nothing extra, no default parameters and no overloads in our own functions.
- This repo is public. Never commit API keys, device names (`devices.local` is ignored) or anyone's commute.
- Texts are in English and Korean, in `SMTP/SMTP/*.xcstrings`.
- `swift test` runs the tests of `SMTP/SMTP/Model`, also without Xcode. `./build.sh` builds the app and puts it on the phone.
