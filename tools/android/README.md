# Debug signing key

`patina-debug.keystore` signs the debug APK that CI builds. It's a debug key only
(store and key password `android`, alias `androiddebugkey`), so it's safe to keep in the repo.

It needs to stay the same between builds: Android only installs an update over an existing
app if both are signed with the same key. If CI made a new key each run, every new APK
would need an uninstall first, which also wipes save data.

A release build for the Play Store needs its own private key, kept out of the repo (for
example as a GitHub Actions secret).
