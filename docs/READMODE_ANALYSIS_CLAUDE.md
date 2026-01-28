# Markdown Read Mode Analysis & Improvement Proposal

*Analysis date: January 2026*

---

## Executive Summary

markjason's Read Mode has a solid foundation with thoughtful typography choices (iA Writer fonts, blue heading hierarchy, warm color palette). However, the current implementation feels **dense** rather than **spacious**. The core issue isn't any single value—it's the cumulative effect of spacing that's adequate but not generous.

The difference between "good" and "delightful" in reading experiences comes down to **breathing room**.

---

## Part 1: Current Implementation Analysis

### What It Does Well

1. **Font choice is excellent**: iA Writer Quattro is purpose-built for reading. The decision to use it for Read Mode while keeping Mono for Raw is correct.

2. **Heading hierarchy works**: Blue color gradient (H1→H6) provides visual scanning. This matches brand guidelines and feels intentional.

3. **Warm color palette**: The off-white text on warm near-black (`#141210`) is easier on eyes than harsh pure white/black.

4. **Responsive margins**: Content width caps at 700px with dynamic margins—this is the right approach.

5. **Code block styling**: Background color, syntax highlighting, and padding are functional.

### What Needs Work

#### 1. Line Height (Current: 1.75× base)

The `lineHeightMultiple: 1.75` sounds generous, but combined with 17pt font and 20px paragraph spacing, lines feel close together. The issue is the **ratio between line height and paragraph spacing**.

**Current effective spacing:**
- Line height: ~30px (17pt × 1.75)
- Paragraph spacing: 20px

This creates a rhythm where paragraphs don't feel distinct enough from line wraps within a paragraph.

#### 2. Paragraph Spacing (Current: 20px)

20px is fine for dense documentation, not ideal for pleasurable reading. Compare:
- iA Writer: ~24-28px equivalent
- Typora: ~1.5× line height
- Obsidian: Configurable, but defaults favor more space

#### 3. Heading Spacing

The heading spacing values are reasonable but could be more generous at the top:

```
Current: [(40, 18), (36, 16), (30, 14), (26, 14), (22, 12), (18, 12)]
         (before, after)
```

H1 with 40px before looks okay. But H2/H3 feel cramped when they follow dense content.

#### 4. List Item Spacing (Current: 10px)

This is tight. Lists become walls of text. Each bullet should breathe.

#### 5. Code Block Integration

Code blocks use `paragraphSpacing: 18, spacingBefore: 14`. The asymmetry is odd—there's more space after than before, which feels off.

#### 6. Blockquote Styling

Current: italic font + indentation + left border. The padding (`spacingBefore: 8, paragraphSpacing: 14`) is the tightest of all elements. Blockquotes should stand out, not feel squeezed.

#### 7. Container Insets

```swift
textView.textContainerInset = NSSize(width: 80, height: 72 + additionalTopInset)
```

The 72px top padding is fine, but the horizontal margin calculation could be more elegant:

```swift
let targetContentWidth = min(Theme.maxContentWidth, width * 0.7)
let horizontalMargin = max(72, (width - targetContentWidth) / 2)
```

The `width * 0.7` creates a weird intermediate state between narrow and wide windows. The jump from percentage-based to fixed-width feels abrupt.

---

## Part 2: Best-in-Class Comparison

### iA Writer (the gold standard)

**Philosophy:** "Focus on writing, not formatting."

**Key characteristics:**
- **Line height**: 1.7-1.8× (similar to markjason, but feels different due to...)
- **Paragraph spacing**: 1 full line height (crucial difference)
- **Font size**: 18pt default (slightly larger than markjason's 17pt)
- **Margins**: Generous—approximately 15-20% of window width minimum
- **No syntax coloring in preview**: Pure black text. Headings are just larger, not colored.
- **Blockquotes**: No background, just left border + slight indent

**Why it works:** Everything is the same color, so your eye flows smoothly. Size and weight do all the work.

### Typora

**Philosophy:** "What you see is what you get" with live rendering.

**Key characteristics:**
- **Paragraph spacing**: Proportional to font size (scales)
- **Heading spacing**: Very generous before (2-3× line height for H1)
- **Code blocks**: Subtle background with rounded corners
- **Lists**: Generous spacing between items (10-12px minimum)
- **Tables**: Properly padded cells with visible but subtle borders

**Why it works:** Feels like a designed document, not rendered markdown.

### Obsidian Reading View

**Philosophy:** "Your way, customizable."

**Key characteristics:**
- **Default theme**: More spacing than editing mode
- **Heading hierarchy**: Size + weight, minimal color
- **Content width**: Caps at ~700-750px (similar to markjason)
- **Line height**: Community themes often push to 1.8-2.0×

**Why it works:** Defaults are safe; power users customize.

---

## Part 3: What Makes Reading "Nice" vs "Cluttered"

### The Breathing Room Principle

A well-designed reading experience has **predictable vertical rhythm**. Your eye knows where to land next without searching.

**Cluttered feeling comes from:**
1. **Inconsistent spacing ratios** — Different elements have unrelated spacing values
2. **Too many visual markers** — Colors, borders, backgrounds all competing
3. **Insufficient paragraph separation** — Hard to see where one thought ends and another begins
4. **Tight lists** — Bullet points become a wall

**Nice feeling comes from:**
1. **One clear baseline rhythm** — Usually the line height
2. **Spacing in multiples** — Paragraph = 1.5× line, H2 = 2× line, H1 = 3× line
3. **Minimal color** — Let typography do the work
4. **Generous whitespace** — When in doubt, add more

### The 60% Rule

In great reading experiences, approximately 60% of the screen is whitespace. This includes:
- Margins
- Line height gaps
- Paragraph gaps
- Before/after headings

Current markjason Read Mode is closer to 50%.

---

## Part 4: Specific Improvement Proposals

### Typography Adjustments

#### Line Height
```swift
// Current
lineHeightMultiple: 1.75

// Proposed
lineHeightMultiple: 1.85
```

Rationale: The extra 0.1 compounds across a full screen of text. 10 lines = 1 extra line of breathing room.

#### Paragraph Spacing
```swift
// Current
baseParagraphStyle = makeStyle(paragraphSpacing: 20)

// Proposed
baseParagraphStyle = makeStyle(paragraphSpacing: 28)
```

Rationale: Paragraphs should feel like distinct units. 28px ≈ nearly one line height, creating clear visual separation.

#### Base Font Size
```swift
// Current
let quattroRegular = NSFont(name: "iAWriterQuattroS-Regular", size: 17)

// Proposed
let quattroRegular = NSFont(name: "iAWriterQuattroS-Regular", size: 18)
```

Rationale: Reading benefits from slightly larger text than editing. 18pt is the sweet spot for sustained reading on screens.

### Heading Spacing

```swift
// Current
let headingSpacings: [(CGFloat, CGFloat)] = [
    (40, 18), (36, 16), (30, 14), (26, 14), (22, 12), (18, 12)
]

// Proposed
let headingSpacings: [(CGFloat, CGFloat)] = [
    (56, 24),  // H1: major section break
    (48, 20),  // H2: clear subsection
    (40, 18),  // H3: topic change
    (32, 16),  // H4: subtle break
    (28, 14),  // H5: minor heading
    (24, 14)   // H6: inline-ish
]
```

Rationale: More space *before* headings matters more than after. The heading introduces what comes next, so it should feel attached to what follows, not what came before.

### List Item Spacing

```swift
// Current
listItemParagraphStyle = makeStyle(lineHeightMultiple: 1.7, paragraphSpacing: 10)

// Proposed
listItemParagraphStyle = makeStyle(lineHeightMultiple: 1.75, paragraphSpacing: 16)
```

Rationale: Lists often contain important information that users scan. Each item deserves its own visual space.

### Code Block Spacing

```swift
// Current
codeBlockParagraphStyle = makeStyle(
    lineHeightMultiple: 1.55,
    paragraphSpacing: 18,
    spacingBefore: 14,
    headIndent: 24,
    tailIndent: -24
)

// Proposed
codeBlockParagraphStyle = makeStyle(
    lineHeightMultiple: 1.5,
    paragraphSpacing: 24,  // Symmetric with before
    spacingBefore: 24,     // Equal top/bottom
    headIndent: 20,
    tailIndent: -20
)
```

Rationale: Code blocks are interruptions to reading flow. They need equal spacing top and bottom to feel balanced.

### Blockquote Styling

```swift
// Current
blockquoteParagraphStyle = makeStyle(
    lineHeightMultiple: 1.7,
    paragraphSpacing: 14,
    spacingBefore: 8,
    headIndent: 28
)

// Proposed
blockquoteParagraphStyle = makeStyle(
    lineHeightMultiple: 1.75,
    paragraphSpacing: 20,
    spacingBefore: 20,
    headIndent: 32
)
```

Rationale: Blockquotes are "someone else's voice"—they should visually step back from the main content.

### Color Simplification (Optional but Recommended)

Current: Blue heading gradient, colored bullets, colored blockquotes.

**Alternative approach:**
```swift
// Make headings the same color as body text, just larger/bolder
static let text = NSColor(red: 0.72, green: 0.70, blue: 0.68, alpha: 1)

// Headings: same color, different weight/size
static let h1 = text  // Or slightly brighter: 0.82 gray
static let h2 = text
// etc.

// Bullets: same as text
static let listBullet = text
```

**Why:** Removing the blue from headings would create a calmer reading experience. The size hierarchy is enough. This is a matter of taste—the current blue is fine, just busier than iA Writer style.

If keeping colors, consider making them more subtle:
```swift
// Softer heading tints (barely there)
static let h1 = NSColor(red: 0.75, green: 0.73, blue: 0.76, alpha: 1)  // Hint of cool
static let h2 = NSColor(red: 0.74, green: 0.72, blue: 0.74, alpha: 1)
```

### Thematic Break (Horizontal Rule)

```swift
// Current
thematicBreakParagraphStyle = makeStyle(paragraphSpacing: 32, spacingBefore: 32)
let thematicBreak = "· · ·"

// Proposed
thematicBreakParagraphStyle = makeStyle(paragraphSpacing: 48, spacingBefore: 48)
// Keep "· · ·" or consider just extra whitespace
```

Rationale: Thematic breaks indicate major section changes. They deserve serious vertical space.

### Container Insets

```swift
// Current
let targetContentWidth = min(Theme.maxContentWidth, width * 0.7)
let horizontalMargin = max(72, (width - targetContentWidth) / 2)

// Proposed
let targetContentWidth = Theme.maxContentWidth  // Always 700
let horizontalMargin = max(80, (width - targetContentWidth) / 2)
```

Rationale: Remove the `width * 0.7` intermediate behavior. Either the window is wide enough for 700px content, or it's narrow and content fills available space. The transition should be crisp, not gradual.

Also increase top margin:
```swift
// Current
let verticalMargin: CGFloat = 72 + additionalTopInset

// Proposed
let verticalMargin: CGFloat = 96 + additionalTopInset
```

### Letter Spacing

```swift
// Current base
.kern: 0.2

// Proposed
.kern: 0.3
```

Rationale: iA Writer Quattro is designed for tight spacing in print. On screen, slightly looser tracking improves readability. 0.3 is subtle but noticeable.

---

## Part 5: Structural Changes (If Feeling Ambitious)

### 1. Separate Read Mode Stylesheet

Currently, `ResourcePool.swift` serves both rendering needs. Consider splitting:

```
ResourcePool.swift          → Core resources, shared
ReadModeStyles.swift        → Read-specific paragraph styles
```

This would allow A/B testing different spacing profiles.

### 2. User-Configurable Spacing

Add to `AppSettings.swift`:
```swift
enum ReadingDensity: String, CaseIterable {
    case compact    // Current values
    case comfortable // Proposed values
    case spacious   // Even more generous
}
```

This respects that some users want density for technical docs, others want spaciousness for prose.

### 3. Responsive Font Size

```swift
// Scale font based on window width
let fontSize: CGFloat = switch windowWidth {
    case ..<600: 16
    case 600..<900: 17
    case 900..<1200: 18
    case 1200...: 19
}
```

Larger windows = larger text. This is how macOS system preferences and many websites work.

---

## Part 6: Implementation Priority

### Phase 1: Quick Wins (Do Now)
1. Increase `baseParagraphStyle` paragraph spacing to 28
2. Increase heading spacing before values by ~40%
3. Increase list item spacing to 16

**Estimated impact:** Immediately more spacious, minimal code change.

### Phase 2: Typography Refinement
1. Bump base font to 18pt
2. Adjust line height to 1.85
3. Increase container top margin to 96

**Estimated impact:** Noticeably better reading flow.

### Phase 3: Polish
1. Consider color simplification
2. Symmetric code block spacing
3. Letter spacing adjustment

**Estimated impact:** Professional, publication-quality feel.

### Phase 4: Ambitious (If Time Permits)
1. User-configurable spacing density
2. Responsive font sizing

---

## Summary of Key Numbers

| Element | Current | Proposed |
|---------|---------|----------|
| Base font size | 17pt | 18pt |
| Line height | 1.75× | 1.85× |
| Paragraph spacing | 20px | 28px |
| H1 space before | 40px | 56px |
| H2 space before | 36px | 48px |
| H3 space before | 30px | 40px |
| List item spacing | 10px | 16px |
| Code block before/after | 14/18px | 24/24px |
| Blockquote before | 8px | 20px |
| Top container margin | 72px | 96px |
| Letter spacing | 0.2 | 0.3 |

---

## Final Thought

The BUGS-AND-FINISHES.md says: *"The Read view looks better but still a bit cluttered. It needs more space between lines. Make it nice!"*

"Nice" in reading UX means: **you forget you're reading on a screen.** The text flows, paragraphs breathe, and nothing visual interrupts your thoughts.

The current implementation is competent. The proposed changes would make it **luxurious**.

markjason's brand promises a tool for "AI power users who value speed and minimalism over features." The Read Mode should feel like opening a well-designed book—calm, spacious, and focused.

---

*This analysis is opinionated by design. Not all suggestions need to be implemented—choose the ones that match your vision.*
