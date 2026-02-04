# markjason Release Process

## Prerequisites

- Signed & notarized DMG from Xcode/build machine
- DMG placed somewhere accessible (e.g., `~/projects/Markjason-X.XX/`)

## Release Steps

### 1. Upload DMG to GitHub Release

```bash
# Delete old DMG if replacing
gh release delete-asset v0.1-3 markjason-OLD_VERSION.dmg --repo gijsverheijke/markjason-landing -y

# Upload new DMG (filename should match app version)
gh release upload v0.1-3 /path/to/MarkJason-X.XX.dmg --repo gijsverheijke/markjason-landing

# Or rename during upload:
cp /path/to/MarkJason-X.XX.dmg /tmp/markjason-X.XX.dmg
gh release upload v0.1-3 /tmp/markjason-X.XX.dmg --repo gijsverheijke/markjason-landing
```

### 2. Generate Sparkle Signature

```bash
~/projects/markjason/tools/sparkle/bin/sign_update /path/to/MarkJason-X.XX.dmg
```

This outputs:
```
sparkle:edSignature="..." length="..."
```

Save both values for the appcast.

### 3. Update appcast.xml

Edit `~/projects/markjason-landing/appcast.xml`:

```xml
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" xmlns:dc="http://purl.org/dc/elements/1.1/">
    <channel>
        <title>markjason</title>
        <link>https://markjason.sh</link>
        <description>markjason updates</description>
        <language>en</language>
        <item>
            <title>Version X.XX (BUILD)</title>
            <sparkle:version>BUILD</sparkle:version>
            <sparkle:shortVersionString>X.XX</sparkle:shortVersionString>
            <sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
            <pubDate>DATE_HERE</pubDate>
            <enclosure 
                url="https://github.com/gijsverheijke/markjason-landing/releases/download/v0.1-3/markjason-X.XX.dmg"
                sparkle:edSignature="SIGNATURE_FROM_STEP_2"
                length="LENGTH_FROM_STEP_2"
                type="application/octet-stream" />
        </item>
    </channel>
</rss>
```

Upload to release:
```bash
gh release delete-asset v0.1-3 appcast.xml --repo gijsverheijke/markjason-landing -y
gh release upload v0.1-3 ~/projects/markjason-landing/appcast.xml --repo gijsverheijke/markjason-landing
```

### 4. Update Landing Page

Edit `~/projects/markjason-landing/index.html`:

- **Hero section**: Update download URL and version string
- **Download section**: Update download URL and version string

Search and replace:
- Old DMG filename → new DMG filename
- Old version (e.g., `v0.25`) → new version (e.g., `v0.26`)

### 5. Update README

Edit `~/projects/markjason-landing/README.md`:

- Update download link in Install section

### 6. Commit & Push

```bash
cd ~/projects/markjason-landing
git add -A
git commit -m "Release vX.XX"
git push
```

### 7. Verify

- [ ] DMG downloads from markjason.sh
- [ ] App opens without Gatekeeper warning
- [ ] No false "update available" prompt in app
- [ ] Version shows correctly in app's About

---

## Quick Checklist

- [ ] DMG uploaded to GitHub release
- [ ] Sparkle signature generated
- [ ] appcast.xml updated & uploaded
- [ ] Landing page version + links updated
- [ ] README download link updated
- [ ] All changes pushed
- [ ] Tested on a fresh machine

---

## File Locations

| File | Location |
|------|----------|
| Sparkle sign tool | `~/projects/markjason/tools/sparkle/bin/sign_update` |
| Landing page | `~/projects/markjason-landing/index.html` |
| README | `~/projects/markjason-landing/README.md` |
| Appcast | `~/projects/markjason-landing/appcast.xml` |
| GitHub repo | `gijsverheijke/markjason-landing` |
| Release tag | `v0.1-3` (or create new tag for major releases) |
