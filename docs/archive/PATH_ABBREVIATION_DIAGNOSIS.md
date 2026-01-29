# Path Abbreviation Bug Diagnosis

**Date:** 2025-01-29  
**Status:** ROOT CAUSE IDENTIFIED

## Summary

The `abbreviatePath()` function in `FileBrowserView.swift` is correctly implemented and IS being called. However, it **fails silently due to macOS App Sandbox behavior**.

---

## Investigation Results

### 1. Function Exists and Is Correct ✅

**Location:** `markjason/Views/Sidebar/FileBrowserView.swift` lines 407-409

```swift
private func abbreviatePath(_ path: String) -> String {
    return (path as NSString).abbreviatingWithTildeInPath
}
```

### 2. Function Is Being Called ✅

**Called at line 77** in `headerView`:
```swift
Text(abbreviatePath(url.path))
    .font(.system(size: 10, weight: .medium))
    .foregroundColor(Theme.tertiaryTextColor)
    .lineLimit(1)
```

### 3. Root Cause: App Sandbox ❌

**The app is sandboxed!**

Build settings confirm:
```
ENABLE_APP_SANDBOX = YES
```

Container exists at:
```
~/Library/Containers/com.markjason.app/Data
```

---

## Why Abbreviation Fails

### The Problem

`NSString.abbreviatingWithTildeInPath` internally uses `NSHomeDirectory()` to determine what path to replace with `~`.

| Context | `NSHomeDirectory()` returns |
|---------|---------------------------|
| Non-sandboxed | `/Users/gijsmini` |
| **Sandboxed app** | `/Users/gijsmini/Library/Containers/com.markjason.app/Data` |

### What Happens

1. User opens folder: `/Users/gijsmini/projects/markjason`
2. `abbreviatePath()` is called with `/Users/gijsmini/projects/markjason`
3. Inside the sandbox, `NSHomeDirectory()` returns `/Users/gijsmini/Library/Containers/com.markjason.app/Data`
4. `abbreviatingWithTildeInPath` checks: does `/Users/gijsmini/projects/...` start with `/Users/gijsmini/Library/Containers/...`?
5. **No match** → path is returned unchanged!

---

## Proof

From command line (not sandboxed):
```
$ swift -e 'print(("/Users/gijsmini/projects/test" as NSString).abbreviatingWithTildeInPath)'
~/projects/test  ← Works!
```

Inside sandboxed app: **Same input → same output (unchanged)** because `NSHomeDirectory()` returns the container path.

---

## Recommended Fix

Replace the naive implementation with sandbox-aware path abbreviation:

```swift
private func abbreviatePath(_ path: String) -> String {
    // In sandboxed apps, NSHomeDirectory() returns the container path,
    // not the user's actual home directory. We need to detect the real home.
    let realHome = "/Users/" + NSUserName()
    
    if path.hasPrefix(realHome) {
        return "~" + path.dropFirst(realHome.count)
    }
    return path
}
```

Or a more robust version:

```swift
private func abbreviatePath(_ path: String) -> String {
    // Get real home directory (works in sandbox)
    guard let pw = getpwuid(getuid()),
          let homePtr = pw.pointee.pw_dir else {
        return (path as NSString).abbreviatingWithTildeInPath
    }
    let realHome = String(cString: homePtr)
    
    if path.hasPrefix(realHome) {
        return "~" + path.dropFirst(realHome.count)
    }
    return path
}
```

---

## Alternative Solutions

### Option A: Use `NSUserName()` (simplest)
```swift
let realHome = "/Users/" + NSUserName()
```

### Option B: Use `getpwuid()` (most robust)
```swift
let realHome = String(cString: getpwuid(getuid())!.pointee.pw_dir!)
```

### Option C: Disable App Sandbox (not recommended)
Turn off `ENABLE_APP_SANDBOX` in build settings. This would make `abbreviatingWithTildeInPath` work but sacrifices security.

---

## Files Involved

- `markjason/Views/Sidebar/FileBrowserView.swift` (lines 77, 407-409)
- `markjason/markjason.entitlements`
- Project build settings (`ENABLE_APP_SANDBOX = YES`)

---

## Verification Steps After Fix

1. Build and run the app
2. Open a folder in your home directory (e.g., `~/projects/something`)
3. Check sidebar header - path should show `~/projects/something` not `/Users/username/...`
4. Test edge cases:
   - `/Applications/...` → should remain unchanged
   - `/tmp/...` → should remain unchanged
   - `~/Desktop/...` → should show `~/Desktop/...`

---

## Conclusion

**This is NOT a bug in the code logic or build process.** The implementation is correct but uses an API that behaves differently in sandboxed apps. The fix is straightforward: use `NSUserName()` or `getpwuid()` to get the real home directory instead of relying on `abbreviatingWithTildeInPath`.
