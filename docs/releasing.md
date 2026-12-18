# Distributing Terrarium for macOS

The local build uses an ad hoc signature. A public release also needs a Developer ID Application identity with its private key, a Keychain profile for `notarytool` and a current Xcode installation. See [Apple’s notarization workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow).

Use a clean checkout of the release commit on an Apple silicon Mac. Confirm the short version and build number in `Info.plist`. Set `SIGNING_IDENTITY` to the Developer ID Application certificate fingerprint and `NOTARY_PROFILE` to the profile name in your shell. Keep credentials in Keychain.

## Sign and submit

Run each step from the repository root in the same terminal. Stop if any command fails.

```sh
stage="$(mktemp -d)"
./build.sh "$stage/local"
ditto --norsrc --noextattr "$stage/local/Terrarium.app" "$stage/Terrarium.app"
codesign --force --options runtime --timestamp --sign "${SIGNING_IDENTITY:?}" "$stage/Terrarium.app"
codesign --verify --deep --strict --verbose=2 "$stage/Terrarium.app"
ditto -c -k --keepParent "$stage/Terrarium.app" "$stage/submission.zip"
xcrun notarytool submit "$stage/submission.zip" --keychain-profile "${NOTARY_PROFILE:?}" --wait
```

Keep the submission ID. Proceed only when Apple returns `Accepted`. If review fails, inspect the report with `xcrun notarytool log SUBMISSION_ID --keychain-profile "$NOTARY_PROFILE"`.

## Staple, package and verify

Apple issues the ticket for the app inside the ZIP. Attach it to the app before creating the final archive. Test a fresh extraction of that archive. The `syspolicy_check` command requires macOS 14 or later.

```sh
xcrun stapler staple "$stage/Terrarium.app"
ditto -c -k --keepParent --norsrc --noextattr "$stage/Terrarium.app" "$stage/Terrarium-macOS.zip"
ditto -x -k "$stage/Terrarium-macOS.zip" "$stage/verify"
app="$stage/verify/Terrarium.app"
xcrun stapler validate "$app"
codesign --verify --deep --strict --verbose=2 "$app"
spctl --assess --type execute --verbose=3 "$app"
syspolicy_check distribution "$app"
shasum -a 256 "$stage/Terrarium-macOS.zip"
```

Require Gatekeeper to report `Notarized Developer ID`. Upload `$stage/Terrarium-macOS.zip` as the release asset and include its SHA-256 in the release notes. Verify the public download against that digest and repeat the checks on the downloaded app.
