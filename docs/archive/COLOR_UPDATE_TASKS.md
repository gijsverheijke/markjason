# Color Update Tasks

**Goal:** Update brand colors and apply consistently across app + landing page

## Color Scheme

| Element | OLD | NEW |
|---------|-----|-----|
| Markdown (#) | `#22c55e` (Green) | `#3b82f6` (Blue) |
| JSON ({}) | `#f59e0b` (Orange) | `#f59e0b` (Keep) |

Blue chosen: `#3b82f6` — already exists in landing page as `--accent-blue`

---

## TASK 1: Landing Page (markjason-landing repo)

### 1.1 style.css
- Line 17: Change `--accent-md: #22c55e;` → `--accent-md: #3b82f6;`
- Update comment from "Green for markdown" to "Blue for markdown"

### 1.2 404.html
- Line 17: Change `--accent-md: #22c55e;` → `--accent-md: #3b82f6;`

### 1.3 favicon.svg
- Line 3: Change `fill="#22c55e"` → `fill="#3b82f6"` for the # character

---

## TASK 2: Main App - Logo (markjason repo)

### 2.1 LogoView.swift
- Line 9: `private let hashColor = Color(hex: "22c55e")` → `Color(hex: "3b82f6")`
- Line 50: Same change in `LogoGlyph`
- Update comments from "Green" to "Blue"

---

## TASK 3: Main App - File Type Colors

### 3.1 FileBrowserView.swift
- Line 178: `Color(hex: "22c55e")` → `Color(hex: "3b82f6")` for .md files

### 3.2 FileNamingDialog.swift
- Line 72: `Color(hex: "22c55e")` → `Color(hex: "3b82f6")` for .md indicator

### 3.3 Theme.swift
Already has `markdownColor = Color(hex: "8bb8d4")` (soft blue) — consider aligning to brand blue or keeping soft version. Check consistency.

---

## TASK 4: Tab Bar Enhancement

### 4.1 DocumentTabBar.swift
Add subtle file type color indicator:
- Small colored dot/line under tab for file type
- OR tint the tab icon/text subtly with file type color
- Use `Theme.markdownColor` and `Theme.jsonColor` for consistency

Keep it subtle — user should notice but not be distracted.

---

## TASK 5: App Icon

### 5.1 Regenerate app icon PNGs
The app icon uses green # — needs to be blue.

**Location:** `markjason/markjason/Resources/Assets.xcassets/AppIcon.appiconset/`

**Files to regenerate:**
- icon_16x16.png
- icon_32x32.png
- icon_64x64.png
- icon_128x128.png
- icon_256x256.png
- icon_512x512.png
- icon_1024x1024.png

**Approach:** Use a script to generate SVG → PNG at each size, or manually update in a graphics tool.

---

## Implementation Order

1. **Landing page** (quick, text changes) — TASK 1
2. **LogoView.swift** (affects in-app logo) — TASK 2
3. **File type colors in sidebar/dialogs** — TASK 3
4. **Tab bar enhancement** — TASK 4 (may need design decision)
5. **App icon regeneration** — TASK 5 (most complex)

---

## Notes

- Keep orange (#f59e0b) for JSON everywhere — no changes needed
- The soft blue in Theme.swift (#8bb8d4) is for UI elements — brand blue (#3b82f6) is for logo/icons
- Tab bar task is optional/enhancement — discuss if we want colored indicators there
