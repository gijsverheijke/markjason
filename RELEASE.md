# markjason Release Process

This guide is for maintainers publishing the official macOS build. It assumes
access to the Apple Developer ID certificate, notarization profile, Sparkle
private key, and the official GitHub release repository.

The source repository no longer carries a root `appcast.xml`. The live Sparkle
feed is published as a release asset in `gijsverheijke/markjason-landing`, and
the app checks:

```text
https://github.com/gijsverheijke/markjason-landing/releases/latest/download/appcast.xml
```

## Release Rules

- Create one versioned GitHub release per app version.
- Publish the release only after both `markjason-$VERSION.dmg` and `appcast.xml`
  are attached to the draft.
- Increment both the marketing version and build number before building.
- Keep build artifacts outside the source checkout.
- Do not publish a release before the notarized DMG has been installed and
  tested locally.

## Variables

Set these paths for your machine before running the commands below:

```bash
VERSION=X.XX
APP_REPO=/path/to/markjason
LANDING_REPO=/path/to/markjason-landing
BUILD_DIR=/path/to/release-work/markjason-$VERSION
SIGN_UPDATE=/path/to/Sparkle/bin/sign_update
TEAM_ID=YOUR_TEAM_ID
SIGNING_IDENTITY="Developer ID Application: Your Name ($TEAM_ID)"
NOTARY_PROFILE=notarytool
```

## 1. Build and Notarize

Check that the project version matches the release:

```bash
cd "$APP_REPO/markjason"
git pull --ff-only
grep -E "MARKETING_VERSION|CURRENT_PROJECT_VERSION" markjason.xcodeproj/project.pbxproj | head -4
```

Archive the app:

```bash
mkdir -p "$BUILD_DIR"

xcodebuild -scheme markjason -configuration Release \
  -archivePath "$BUILD_DIR/markjason.xcarchive" archive \
  CODE_SIGN_IDENTITY="$SIGNING_IDENTITY" \
  DEVELOPMENT_TEAM="$TEAM_ID"
```

Create `ExportOptions.plist` in `BUILD_DIR`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>developer-id</string>
    <key>teamID</key>
    <string>YOUR_TEAM_ID</string>
</dict>
</plist>
```

Export, package, sign, notarize, and staple the DMG:

```bash
cd "$BUILD_DIR"

xcodebuild -exportArchive \
  -archivePath markjason.xcarchive \
  -exportPath markjason-export \
  -exportOptionsPlist ExportOptions.plist

mkdir -p dmg-staging
cp -R markjason-export/markjason.app dmg-staging/
ln -sf /Applications dmg-staging/Applications
hdiutil create -volname "markjason" -srcfolder dmg-staging -ov -format UDZO "markjason-$VERSION.dmg"
rm -rf dmg-staging

codesign --force --sign "$SIGNING_IDENTITY" "markjason-$VERSION.dmg"
xcrun notarytool submit "markjason-$VERSION.dmg" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "markjason-$VERSION.dmg"
```

Install and launch the DMG locally before continuing.

## 2. Prepare Sparkle Appcast

Generate the Sparkle signature:

```bash
"$SIGN_UPDATE" "$BUILD_DIR/markjason-$VERSION.dmg"
```

Update `LANDING_REPO/appcast.xml` with:

- `sparkle:version`: the app build number (`CFBundleVersion`)
- `sparkle:shortVersionString`: the marketing version
- `pubDate`: the release date
- `sparkle:edSignature`: value from `sign_update`
- `length`: value from `sign_update`
- enclosure URL:
  `https://github.com/gijsverheijke/markjason-landing/releases/download/$VERSION/markjason-$VERSION.dmg`

## 3. Publish GitHub Release

Create the release as a draft:

```bash
gh release create "$VERSION" \
  --repo gijsverheijke/markjason-landing \
  --title "markjason $VERSION" \
  --notes-file "$APP_REPO/releasenotes/v$VERSION.md" \
  --draft
```

Upload the required assets:

```bash
gh release upload "$VERSION" "$BUILD_DIR/markjason-$VERSION.dmg" \
  --repo gijsverheijke/markjason-landing --clobber

gh release upload "$VERSION" "$LANDING_REPO/appcast.xml" \
  --repo gijsverheijke/markjason-landing --clobber
```

Verify the draft contains both assets:

```bash
gh release view "$VERSION" --repo gijsverheijke/markjason-landing \
  --json assets --jq '.assets[].name'
```

Publish the draft:

```bash
gh release edit "$VERSION" --repo gijsverheijke/markjason-landing --draft=false
```

## 4. Verify

- DMG downloads from the official site.
- Latest appcast downloads from the Sparkle feed URL above.
- App opens without a Gatekeeper warning.
- About window shows the expected version.
- Sparkle update works from the previous public version.

## Legacy Note

Versions 0.27 through 0.33 were uploaded as assets on the legacy `0.27`
release. Do not delete or move those assets. Starting with 0.34, use versioned
releases.
