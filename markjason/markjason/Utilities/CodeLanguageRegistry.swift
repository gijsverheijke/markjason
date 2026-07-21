import Foundation

/// Catalogue of recognized plain-text and source-code formats.
/// Used to decide whether a file is openable as a text document and to pick a
/// syntax highlighting language hint. Markdown, JSON, JSONC, and .env files
/// have dedicated `DocumentType` cases and are NOT listed here — those routes
/// remain unchanged.
struct CodeLanguage: Equatable {
    /// Identifier passed to `SyntaxHighlighter.highlight(code:language:)`.
    let identifier: String
    /// Human-readable label (used in display contexts).
    let displayName: String
    /// File extensions associated with this language (lowercase, no dot).
    let extensions: [String]
}

enum CodeLanguageRegistry {
    static let all: [CodeLanguage] = [
        CodeLanguage(identifier: "plaintext",   displayName: "Plain Text",   extensions: ["txt", "text"]),
        CodeLanguage(identifier: "log",         displayName: "Log",          extensions: ["log"]),
        CodeLanguage(identifier: "diff",        displayName: "Diff",         extensions: ["diff", "patch"]),
        CodeLanguage(identifier: "csv",         displayName: "CSV",          extensions: ["csv", "tsv"]),

        // Web
        CodeLanguage(identifier: "html",        displayName: "HTML",         extensions: ["html", "htm", "xhtml"]),
        CodeLanguage(identifier: "xml",         displayName: "XML",          extensions: ["xml", "xsd", "xsl", "xslt", "plist", "svg", "rss", "atom"]),
        CodeLanguage(identifier: "css",         displayName: "CSS",          extensions: ["css"]),
        CodeLanguage(identifier: "scss",        displayName: "SCSS",         extensions: ["scss", "sass"]),
        CodeLanguage(identifier: "less",        displayName: "Less",         extensions: ["less"]),
        CodeLanguage(identifier: "vue",         displayName: "Vue",          extensions: ["vue"]),
        CodeLanguage(identifier: "svelte",      displayName: "Svelte",       extensions: ["svelte"]),

        // Apple / mainstream
        CodeLanguage(identifier: "swift",       displayName: "Swift",        extensions: ["swift"]),
        CodeLanguage(identifier: "objectivec",  displayName: "Objective-C",  extensions: ["m", "mm"]),

        // JavaScript / TypeScript
        CodeLanguage(identifier: "javascript",  displayName: "JavaScript",   extensions: ["js", "mjs", "cjs", "jsx"]),
        CodeLanguage(identifier: "typescript",  displayName: "TypeScript",   extensions: ["ts", "tsx"]),

        // Backend / general-purpose
        CodeLanguage(identifier: "python",      displayName: "Python",       extensions: ["py", "pyw", "pyi"]),
        CodeLanguage(identifier: "ruby",        displayName: "Ruby",         extensions: ["rb", "rbw"]),
        CodeLanguage(identifier: "go",          displayName: "Go",           extensions: ["go"]),
        CodeLanguage(identifier: "rust",        displayName: "Rust",         extensions: ["rs"]),
        CodeLanguage(identifier: "java",        displayName: "Java",         extensions: ["java"]),
        CodeLanguage(identifier: "kotlin",      displayName: "Kotlin",       extensions: ["kt", "kts"]),
        CodeLanguage(identifier: "scala",       displayName: "Scala",        extensions: ["scala", "sc"]),
        CodeLanguage(identifier: "groovy",      displayName: "Groovy",       extensions: ["groovy", "gvy", "gradle"]),
        CodeLanguage(identifier: "dart",        displayName: "Dart",         extensions: ["dart"]),
        CodeLanguage(identifier: "csharp",      displayName: "C#",           extensions: ["cs"]),
        CodeLanguage(identifier: "fsharp",      displayName: "F#",           extensions: ["fs", "fsi", "fsx"]),
        CodeLanguage(identifier: "vb",          displayName: "Visual Basic", extensions: ["vb", "vbs"]),

        // Systems / C-family
        CodeLanguage(identifier: "c",           displayName: "C",            extensions: ["c", "h"]),
        CodeLanguage(identifier: "cpp",         displayName: "C++",          extensions: ["cpp", "cxx", "cc", "hpp", "hxx", "hh", "ipp"]),
        CodeLanguage(identifier: "zig",         displayName: "Zig",          extensions: ["zig"]),

        // Functional / academic
        CodeLanguage(identifier: "haskell",     displayName: "Haskell",      extensions: ["hs", "lhs"]),
        CodeLanguage(identifier: "ocaml",       displayName: "OCaml",        extensions: ["ml", "mli"]),
        CodeLanguage(identifier: "elixir",      displayName: "Elixir",       extensions: ["ex", "exs"]),
        CodeLanguage(identifier: "erlang",      displayName: "Erlang",       extensions: ["erl", "hrl"]),
        CodeLanguage(identifier: "clojure",     displayName: "Clojure",      extensions: ["clj", "cljs", "cljc", "edn"]),
        CodeLanguage(identifier: "lisp",        displayName: "Lisp",         extensions: ["lisp", "lsp", "el"]),
        CodeLanguage(identifier: "scheme",      displayName: "Scheme",       extensions: ["scm", "ss"]),
        CodeLanguage(identifier: "julia",       displayName: "Julia",        extensions: ["jl"]),
        CodeLanguage(identifier: "r",           displayName: "R",            extensions: ["r"]),

        // Shells / scripts
        CodeLanguage(identifier: "shell",       displayName: "Shell",        extensions: ["sh", "bash", "zsh", "fish", "ksh", "command"]),
        CodeLanguage(identifier: "powershell",  displayName: "PowerShell",   extensions: ["ps1", "psm1", "psd1"]),
        CodeLanguage(identifier: "batch",       displayName: "Batch",        extensions: ["bat", "cmd"]),
        CodeLanguage(identifier: "perl",        displayName: "Perl",         extensions: ["pl", "pm"]),
        CodeLanguage(identifier: "lua",         displayName: "Lua",          extensions: ["lua"]),
        CodeLanguage(identifier: "php",         displayName: "PHP",          extensions: ["php"]),

        // Config / data
        CodeLanguage(identifier: "yaml",        displayName: "YAML",         extensions: ["yaml", "yml"]),
        CodeLanguage(identifier: "toml",        displayName: "TOML",         extensions: ["toml"]),
        CodeLanguage(identifier: "ini",         displayName: "INI",          extensions: ["ini", "cfg", "conf", "properties"]),
        CodeLanguage(identifier: "dockerfile",  displayName: "Dockerfile",   extensions: ["dockerfile", "containerfile"]),
        CodeLanguage(identifier: "makefile",    displayName: "Makefile",     extensions: ["mk", "make"]),
        CodeLanguage(identifier: "cmake",       displayName: "CMake",        extensions: ["cmake"]),

        // Database
        CodeLanguage(identifier: "sql",         displayName: "SQL",          extensions: ["sql"]),
        CodeLanguage(identifier: "graphql",     displayName: "GraphQL",      extensions: ["graphql", "gql"]),
        CodeLanguage(identifier: "proto",       displayName: "Protobuf",     extensions: ["proto"]),

        // Misc
        CodeLanguage(identifier: "tex",         displayName: "LaTeX",        extensions: ["tex", "ltx", "sty", "cls"]),
        CodeLanguage(identifier: "bibtex",      displayName: "BibTeX",       extensions: ["bib"]),
        CodeLanguage(identifier: "rst",         displayName: "reStructuredText", extensions: ["rst"]),
        CodeLanguage(identifier: "adoc",        displayName: "AsciiDoc",     extensions: ["adoc", "asciidoc"]),
        CodeLanguage(identifier: "org",         displayName: "Org",          extensions: ["org"]),
        CodeLanguage(identifier: "nim",         displayName: "Nim",          extensions: ["nim", "nims"]),
        CodeLanguage(identifier: "crystal",     displayName: "Crystal",      extensions: ["cr"]),
        CodeLanguage(identifier: "solidity",    displayName: "Solidity",     extensions: ["sol"]),
        CodeLanguage(identifier: "terraform",   displayName: "Terraform",    extensions: ["tf", "tfvars", "hcl"]),
        CodeLanguage(identifier: "nginx",       displayName: "nginx",        extensions: ["nginx"]),
    ]

    /// Lowercase extension → language.
    private static let byExtension: [String: CodeLanguage] = {
        var map: [String: CodeLanguage] = [:]
        for lang in all {
            for ext in lang.extensions {
                map[ext] = lang
            }
        }
        return map
    }()

    /// Lowercase full filename → language (for extensionless files like `Dockerfile`).
    private static let bySpecialFilename: [String: CodeLanguage] = {
        func lookup(_ id: String) -> CodeLanguage {
            return all.first { $0.identifier == id }!
        }
        return [
            "dockerfile":       lookup("dockerfile"),
            "containerfile":    lookup("dockerfile"),
            "makefile":         lookup("makefile"),
            "gnumakefile":      lookup("makefile"),
            "rakefile":         lookup("ruby"),
            "gemfile":          lookup("ruby"),
            "podfile":          lookup("ruby"),
            "vagrantfile":      lookup("ruby"),
            "brewfile":         lookup("ruby"),
            "cmakelists.txt":   lookup("cmake"),
            ".gitignore":       lookup("plaintext"),
            ".gitattributes":   lookup("plaintext"),
            ".gitmodules":      lookup("ini"),
            ".dockerignore":    lookup("plaintext"),
            ".editorconfig":    lookup("ini"),
            ".prettierrc":      lookup("javascript"),
            ".eslintrc":        lookup("javascript"),
            ".babelrc":         lookup("javascript"),
            ".npmrc":           lookup("ini"),
            ".yarnrc":          lookup("ini"),
            ".nvmrc":           lookup("plaintext"),
            ".ruby-version":    lookup("plaintext"),
            ".python-version": lookup("plaintext"),
            ".tool-versions":   lookup("plaintext"),
            ".bashrc":          lookup("shell"),
            ".bash_profile":    lookup("shell"),
            ".zshrc":           lookup("shell"),
            ".profile":         lookup("shell"),
            "procfile":         lookup("plaintext"),
            "license":          lookup("plaintext"),
            "readme":           lookup("plaintext"),
            "authors":          lookup("plaintext"),
            "contributors":     lookup("plaintext"),
            "changelog":        lookup("plaintext"),
            "copying":          lookup("plaintext"),
        ]
    }()

    /// Returns true if the given lowercase extension is a recognized text/code format.
    static func isRecognizedExtension(_ ext: String) -> Bool {
        return byExtension[ext.lowercased()] != nil
    }

    /// Returns true if the filename (e.g. `Dockerfile`) is a recognized text/code file.
    static func isRecognizedFilename(_ filename: String) -> Bool {
        return bySpecialFilename[filename.lowercased()] != nil
    }

    /// Returns the CodeLanguage that matches this URL by special filename or by
    /// file extension. Returns `nil` if neither matches.
    static func language(for url: URL) -> CodeLanguage? {
        let filename = url.lastPathComponent.lowercased()
        if let match = bySpecialFilename[filename] {
            return match
        }
        let ext = url.pathExtension.lowercased()
        guard !ext.isEmpty else { return nil }
        return byExtension[ext]
    }

    /// Convenience: is this URL recognized as a generic text/code file?
    /// (Markdown / JSON / JSONC / .env are handled elsewhere and not in this registry.)
    static func isRecognized(url: URL) -> Bool {
        return language(for: url) != nil
    }
}
