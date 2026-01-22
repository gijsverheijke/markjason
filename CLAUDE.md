# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**markjason** is a macOS desktop application - a lightweight, fast reader and editor for Markdown (.md) and JSON (.json) files. Built for people who work with AI and accumulate many markdown files.

## Current Status

This is a greenfield project. Only the specification document (`markjason.md`) exists. Implementation has not started.

## Core Requirements

- **Performance**: Must open instantly and use minimal memory (otherwise users would just use their IDE)
- **File types**: Only .md and .json files
- **Dark mode**: Always dark, no light mode
- **Zero config**: No accounts, no payments, just works

## Key Features to Implement

1. **Markdown display**: Two modes - raw editing and formatted preview
2. **JSON display**: Syntax highlighting with instant validity checking
3. **File browser**: Collapsible left sidebar with color-coded .md and .json files
4. **Auto-save**: On by default, clearly visible indicator, can be toggled off
5. **Drag-and-drop**: Open files by dropping them into the app
6. **Default app prompt**: Ask user to set as default for .md and .json files
7. **Undo/redo**: Robust controls

## Design Principles

- Apple-style minimalism: "It's not about how it looks, it's about how it works"
- Grayscale UI with color only for functional elements (syntax highlighting, action buttons)
- No purple
- Thoughtful typography - readable and pleasant
- Instant visual feedback with smooth animations for every action

## Tech Stack (Decided)

- **Swift + SwiftUI** - Native macOS for best performance and memory efficiency
- **Xcode** - Required for development
- **Highlightr** - For syntax highlighting (wraps highlight.js, supports MD + JSON). Can swap to TreeSitter later if needed.
- **AppKit** integration where needed for file system access

## Distribution

- **Notarized DMG** - Direct distribution, no App Store
- Requires Apple Developer account ($99/yr) for notarization
- No App Store review process, faster updates, no 30% cut

## Future Extensibility

- AI/API features can be added later using `URLSession` + `async/await`
- JSON parsing is native with `Codable`
