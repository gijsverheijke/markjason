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

### 2. Archive

```bash
xcodebuild -scheme markjason -configuration Release \
  -archivePath ~/projects/markjason/build/markjason.xcarchive archive \
  CODE_SIGN_IDENTITY="Developer ID Application: Geleijn Cornelis Verheijke (MB5DVTQ3VK)" \
  DEVELOPMENT_TEAM=MB5DVTQ3VK
```

### 3. Export (includes notarization)

```bash
cd ~/projects/markjason/build
xcodebuild -exportArchive \
  -archivePath markjason.xcarchive \
  -exportPath markjason-export \
  -exportOptionsPlist <(cat <<'PLIST'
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
)
```

### 4. Create DMG

```bash
cd ~/projects/markjason/build
mkdir -p dmg-staging
cp -R markjason-export/markjason.app dmg-staging/
ln -sf /Applications dmg-staging/Applications
hdiutil create -volname "markjason" -srcfolder dmg-staging -ov -format UDZO markjason-X.XX.dmg
rm -rf dmg-staging
```

### 5. Sign & notarize DMG

```bash
codesign --force --sign "Developer ID Application: Geleijn Cornelis Verheijke (MB5DVTQ3VK)" markjason-X.XX.dmg
xcrun notarytool submit markjason-X.XX.dmg --keychain-profile "notarytool" --wait
xcrun stapler staple markjason-X.XX.dmg
```

### 6. STOP — Hand DMG to Gijs for testing

Tell Gijs the DMG is ready at `~/projects/markjason/build/markjason-X.XX.dmg`.  
**Do not proceed to Phase 2 until Gijs says "go ahead" or "release it".**

---

## Phase 2: Release (after Gijs approves)

### 1. Upload DMG to GitHub release

```bash
gh release upload 0.27 ~/projects/markjason/build/markjason-X.XX.dmg \
  --repo gijsverheijke/markjason-landing --clobber
```

### 2. Generate Sparkle signature

```bash
~/projects/markjason/tools/sparkle/bin/sign_update ~/projects/markjason/build/markjason-X.XX.dmg
```

Save the `edSignature` and `length` values.

### 3. Update appcast.xml

Edit `~/projects/markjason-landing/appcast.xml` with new version, build number, date, signature, length.

Download URL format: `https://github.com/gijsverheijke/markjason-landing/releases/download/0.27/markjason-X.XX.dmg`

Upload to release:
```bash
gh release delete-asset 0.27 appcast.xml --repo gijsverheijke/markjason-landing -y
gh release upload 0.27 appcast.xml --repo gijsverheijke/markjason-landing
```

### 4. Update landing page & README

In `~/projects/markjason-landing/`:
- `index.html`: search/replace old version → new version, old DMG filename → new
- `README.md`: update download link

### 5. Commit & push

```bash
cd ~/projects/markjason-landing
git add -A
git commit -m "Release vX.XX"
git push
```

### 6. Verify

- [ ] DMG downloads from markjason.sh
- [ ] App opens without Gatekeeper warning
- [ ] Version shows correctly in app's About

---

## File Locations

| File | Location |
|------|----------|
| Sparkle sign tool | `~/projects/markjason/tools/sparkle/bin/sign_update` |
| Landing page | `~/projects/markjason-landing/index.html` |
| README | `~/projects/markjason-landing/README.md` |
| Appcast | `~/projects/markjason-landing/appcast.xml` |
| GitHub repo | `gijsverheijke/markjason-landing` |
| Release tag | `0.27` |
| Notarytool profile | `notarytool` (in keychain) |
| Signing identity | `Developer ID Application: Geleijn Cornelis Verheijke (MB5DVTQ3VK)` |
