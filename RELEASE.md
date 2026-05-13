# markjason Release Process

## ⚠️ IMPORTANT: Two-Phase Release

**Phase 1: Build** — Clawd builds, signs, notarizes the DMG  
**Phase 2: Release** — Clawd uploads and updates landing page  

**STOP between phases.** Gijs must test the DMG before Phase 2.  
Never build AND release in one go. Always wait for explicit approval.

---

## Phase 1: Build & Notarize

### 1. Pull latest & check version

```bash
cd ~/projects/markjason/markjason
git pull
grep -E "MARKETING_VERSION|CURRENT_PROJECT_VERSION" markjason.xcodeproj/project.pbxproj | head -4
```

### 2. Create release folder

Build artifacts go in a dedicated folder, NOT inside the markjason repo.

```bash
VERSION=X.XX  # e.g. 0.29
mkdir -p ~/projects/markjason-$VERSION
```

### 3. Archive

```bash
cd ~/projects/markjason/markjason
xcodebuild -scheme markjason -configuration Release \
  -archivePath ~/projects/markjason-$VERSION/markjason.xcarchive archive \
  CODE_SIGN_IDENTITY="Developer ID Application: Geleijn Cornelis Verheijke (MB5DVTQ3VK)" \
  DEVELOPMENT_TEAM=MB5DVTQ3VK
```

### 4. Export (includes notarization)

Write ExportOptions.plist to the release folder, then export:

```bash
cd ~/projects/markjason-$VERSION
cat > ExportOptions.plist <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>developer-id</string>
    <key>teamID</key>
    <string>MB5DVTQ3VK</string>
</dict>
</plist>
PLIST

xcodebuild -exportArchive \
  -archivePath markjason.xcarchive \
  -exportPath markjason-export \
  -exportOptionsPlist ExportOptions.plist
```

### 5. Create DMG

```bash
cd ~/projects/markjason-$VERSION
mkdir -p dmg-staging
cp -R markjason-export/markjason.app dmg-staging/
ln -sf /Applications dmg-staging/Applications
hdiutil create -volname "markjason" -srcfolder dmg-staging -ov -format UDZO markjason-$VERSION.dmg
rm -rf dmg-staging
```

### 6. Sign & notarize DMG

```bash
cd ~/projects/markjason-$VERSION
codesign --force --sign "Developer ID Application: Geleijn Cornelis Verheijke (MB5DVTQ3VK)" markjason-$VERSION.dmg
xcrun notarytool submit markjason-$VERSION.dmg --keychain-profile "notarytool" --wait
xcrun stapler staple markjason-$VERSION.dmg
```

### 7. STOP — Hand DMG to Gijs for testing

Tell Gijs the DMG is ready at `~/projects/markjason-$VERSION/markjason-$VERSION.dmg`.  
**Do not proceed to Phase 2 until Gijs says "go ahead" or "release it".**

---

## Phase 2: Release (after Gijs approves)

### 1. Create a versioned GitHub release

Create one GitHub release per app version. Do **not** upload new DMGs into the old
legacy `0.27` release anymore.

Critical Sparkle rule: every new release that can become GitHub's **Latest** release
must include `appcast.xml`, because installed apps check:

```text
https://github.com/gijsverheijke/markjason-landing/releases/latest/download/appcast.xml
```

If the newest release does not contain `appcast.xml`, auto-updates can break.

Create the release as a draft first so the DMG and appcast can be uploaded before it
becomes latest:

```bash
VERSION=X.XX  # e.g. 0.34
gh release create "$VERSION" \
  --repo gijsverheijke/markjason-landing \
  --title "markjason $VERSION" \
  --notes-file ~/projects/markjason/releasenotes/v$VERSION.md \
  --draft
```

### 2. Upload DMG to the draft release

```bash
VERSION=X.XX
gh release upload "$VERSION" ~/projects/markjason-$VERSION/markjason-$VERSION.dmg \
  --repo gijsverheijke/markjason-landing --clobber
```

### 3. Generate Sparkle signature

```bash
~/projects/markjason/tools/sparkle/bin/sign_update ~/projects/markjason-$VERSION/markjason-$VERSION.dmg
```

Save the `edSignature` and `length` values. This is not a new GitHub-release
requirement; Sparkle already requires it for every rebuilt DMG.

### 4. Update appcast.xml

Edit `~/projects/markjason-landing/appcast.xml` with new version, build number, date, signature, length.

Download URL format: `https://github.com/gijsverheijke/markjason-landing/releases/download/$VERSION/markjason-$VERSION.dmg`

Example for 0.34:

```xml
<enclosure
    url="https://github.com/gijsverheijke/markjason-landing/releases/download/0.34/markjason-0.34.dmg"
    sparkle:edSignature="..."
    length="..."
    type="application/octet-stream" />
```

Upload `appcast.xml` to the **same versioned draft release**:

```bash
VERSION=X.XX
gh release upload "$VERSION" ~/projects/markjason-landing/appcast.xml \
  --repo gijsverheijke/markjason-landing --clobber
```

### 5. Publish the draft release

Only publish after both required assets are present:

```bash
VERSION=X.XX
gh release view "$VERSION" --repo gijsverheijke/markjason-landing \
  --json assets --jq '.assets[].name'
```

Required output includes:

```text
markjason-X.XX.dmg
appcast.xml
```

Then publish:

```bash
VERSION=X.XX
gh release edit "$VERSION" --repo gijsverheijke/markjason-landing --draft=false
```

### 6. Update landing page & README

In `~/projects/markjason-landing/`:
- `index.html`: search/replace old version → new version, old DMG filename → new
- `README.md`: update download link
- Use the versioned release URL: `https://github.com/gijsverheijke/markjason-landing/releases/download/$VERSION/markjason-$VERSION.dmg`

### 7. Commit & push

```bash
cd ~/projects/markjason-landing
git add -A
git commit -m "Release vX.XX"
git push
```

### 8. Verify

- [ ] DMG downloads from markjason.sh
- [ ] `https://github.com/gijsverheijke/markjason-landing/releases/latest/download/appcast.xml` downloads the new appcast
- [ ] App opens without Gatekeeper warning
- [ ] Version shows correctly in app's About
- [ ] Sparkle update path works from previous version

---

## File Locations

| File | Location |
|------|----------|
| Sparkle sign tool | `~/projects/markjason/tools/sparkle/bin/sign_update` |
| Landing page | `~/projects/markjason-landing/index.html` |
| README | `~/projects/markjason-landing/README.md` |
| Appcast | `~/projects/markjason-landing/appcast.xml` |
| GitHub repo | `gijsverheijke/markjason-landing` |
| Release tag | One tag per version, e.g. `0.34` |
| Notarytool profile | `notarytool` (in keychain) |
| Signing identity | `Developer ID Application: Geleijn Cornelis Verheijke (MB5DVTQ3VK)` |

## Legacy release note

Versions 0.27 through 0.33 were uploaded as assets on the legacy `0.27` release.
Do not delete or move those assets. The release title was renamed to avoid implying
that 0.27 is the latest app version. Starting with 0.34, use versioned releases.
