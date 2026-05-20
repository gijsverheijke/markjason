# Contributing to markjason

Thanks for helping improve markjason. This project is a small native macOS app, so the best contributions are focused, easy to review, and keep the app fast.

## Ground rules

- Keep the app native, fast, and focused on markdown and JSON.
- Respect the brand policy in [TRADEMARKS.md](TRADEMARKS.md).
- Do not add analytics, accounts, telemetry, sync, cloud processing, or subscription logic without prior discussion.
- Keep dependencies minimal and license-compatible.
- Prefer small pull requests over broad rewrites.

## License for contributions

By submitting a pull request or patch, you agree that your contribution is licensed under the Apache License, Version 2.0, unless you clearly state otherwise before it is merged.

## Development setup

Requirements:

- macOS
- Xcode 15.4 or newer
- Git

Clone the repo:

```bash
git clone https://github.com/gijsverheijke/markjason.git
cd markjason
```

Open the project in Xcode:

```bash
open markjason/markjason.xcodeproj
```

Select the `markjason` scheme, then build and run with `Cmd+R`.

## Build locally from Terminal

Resolve Swift Package dependencies:

```bash
cd markjason
xcodebuild -resolvePackageDependencies \
  -scheme markjason \
  -project markjason.xcodeproj
```

Build a debug version without code signing:

```bash
xcodebuild build \
  -scheme markjason \
  -project markjason.xcodeproj \
  -destination 'platform=macOS,arch=arm64' \
  -configuration Debug \
  CODE_SIGNING_ALLOWED=NO
```

Build a release version without code signing:

```bash
xcodebuild build \
  -scheme markjason \
  -project markjason.xcodeproj \
  -destination 'platform=macOS,arch=arm64' \
  -configuration Release \
  CODE_SIGNING_ALLOWED=NO \
  ONLY_ACTIVE_ARCH=NO
```

Official signed and notarized releases are maintainer-only. Contributors do not need Apple Developer signing credentials to build or test normal changes.

## Run tests locally

Build for testing:

```bash
cd markjason
xcodebuild build-for-testing \
  -scheme markjason \
  -project markjason.xcodeproj \
  -destination 'platform=macOS,arch=arm64' \
  -configuration Debug \
  CODE_SIGNING_ALLOWED=NO
```

Run the unit tests:

```bash
xcodebuild test-without-building \
  -scheme markjason \
  -project markjason.xcodeproj \
  -destination 'platform=macOS,arch=arm64' \
  -only-testing:markjasonTests \
  -skip-testing:markjasonTests/FileWatcherServiceTests \
  CODE_SIGNING_ALLOWED=NO
```

The GitHub Actions workflow uses the same basic build/test path. `FileWatcherServiceTests` are skipped in CI because file-watching behavior can be flaky in virtualized runners.

## Manual testing checklist

For UI or behavior changes, please test the relevant file types manually:

- Open, edit, save, and reopen a markdown file.
- Open, edit, save, and reopen a JSON file.
- If your change touches JSON parsing, test valid JSON and malformed JSON.
- If your change touches file monitoring, test an external edit made from another editor.
- If your change touches menus or shortcuts, check the menu item and keyboard shortcut in the running app.

Docs-only changes do not need app testing, but say that clearly in the PR.

## Creating a pull request

1. Fork the repository on GitHub.
2. Create a branch from `main`:

   ```bash
   git checkout main
   git pull origin main
   git checkout -b fix/short-description
   ```

3. Make your change.
4. Build and test locally where relevant.
5. Commit with a clear message:

   ```bash
   git add .
   git commit -m "Fix short description"
   ```

6. Push your branch and open a pull request against `main`:

   ```bash
   git push origin fix/short-description
   ```

In the PR description, include:

- What changed
- Why it changed
- How you tested it
- Screenshots or short videos for UI changes, when useful

## Good first contributions

Good first PRs include:

- Small bug fixes
- Documentation improvements
- Clear UI polish that does not broaden the product scope
- Tests for existing markdown or JSON behavior

Please open an issue first for large features, new dependencies, release/signing changes, or anything that changes the product scope.

## Third-party code and assets

Do not add third-party code, fonts, icons, images, generated assets, or copied snippets unless their license permits redistribution in an Apache-2.0 licensed project.

If you add a dependency or asset, update [NOTICE](NOTICE) or [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) as needed and explain the license impact in the PR.
