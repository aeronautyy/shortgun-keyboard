## What does this change?

<!-- A short description. Link any related issue with "Closes #123". -->

## Why?

<!-- The problem being solved. -->

## How was it verified?

<!-- Tick what applies. -->

- [ ] `./Scripts/run_tests.sh` passes
- [ ] The app builds and runs, and I exercised the change by hand
- [ ] Keyboard sounds still fire globally with the change applied

## Checklist

- [ ] I ran `python3 Tools/generate_xcodeproj.py` if I added or removed a source file
- [ ] New sounds are produced by `Tools/generate_sounds.py`, not committed as raw audio
- [ ] No keyboard data is stored, logged, buffered or transmitted anywhere
- [ ] I did not commit `Config/Signing.local.xcconfig` or any certificate

## Notes for the reviewer

<!-- Anything worth knowing: trade-offs, things you were unsure about. -->
