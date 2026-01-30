# markjason Release plan

## Decisions Locked
- **Version**: 0.1
- **Release notes**: Use README for 0.1
- **Notarization**: Skip for now (do later)

---

## Pre-Launch Checklist

### 1. README ✅
- [x] Public-friendly README in markjason-landing

### 2. Production Build
- [ ] Build release configuration in Xcode
- [ ] Test the .app runs correctly outside Xcode
- [ ] Verify version is set to 0.1 in project settings

### 3. Code Signing
- [ ] Sign with Developer ID (for distribution outside App Store)
- [ ] If no Developer ID yet: can distribute unsigned for now (users right-click → Open)

### 4. DMG Packaging
- [ ] Create DMG with drag-to-Applications layout
- [ ] Test DMG install flow on a clean location

### 5. Sparkle Update Setup
- [ ] Host appcast.xml (GitHub releases or markjason.sh)
- [ ] Configure appcast URL in app
- [ ] Test update cycle:
  - [ ] Install 0.1
  - [ ] Publish fake 0.2 to appcast
  - [ ] Verify app detects and installs update

### 6. Landing Page Updates
- [ ] Remove "Coming soon" badge
- [ ] Add real download link (DMG hosted where?)
- [ ] Update any version references

### 7. Distribution
- [ ] Decide hosting: GitHub Releases vs direct on markjason.sh
- [ ] Upload DMG
- [ ] Verify download works

---

## Post-Launch (Later)
- [ ] Notarization (removes Gatekeeper warnings)
- [ ] Crash reporting
- [ ] Beta update channel
- [ ] Privacy policy
- [ ] LICENSE file

---

## Current Status
**Phase**: Pre-launch tidying
**Next action**: Production build + test
