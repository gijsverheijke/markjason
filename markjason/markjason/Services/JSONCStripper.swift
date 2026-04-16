import Foundation

enum JSONCStripper {
    static func strip(_ text: String) -> String {
        var result = ""
        var i = text.startIndex
        let end = text.endIndex

        while i < end {
            let char = text[i]

            if char == "\"" {
                let next = text.index(after: i)
                result.append(char)
                i = next
                while i < end {
                    let c = text[i]
                    result.append(c)
                    if c == "\\" {
                        i = text.index(after: i)
                        if i < end {
                            result.append(text[i])
                            i = text.index(after: i)
                        }
                        continue
                    }
                    if c == "\"" {
                        i = text.index(after: i)
                        break
                    }
                    i = text.index(after: i)
                }
                continue
            }

            if char == "/" {
                let next = text.index(after: i)
                if next < end && text[next] == "/" {
                    while i < end && text[i] != "\n" {
                        i = text.index(after: i)
                    }
                    continue
                }
                if next < end && text[next] == "*" {
                    i = text.index(after: next)
                    while i < end {
                        if text[i] == "*" {
                            let afterStar = text.index(after: i)
                            if afterStar < end && text[afterStar] == "/" {
                                i = text.index(after: afterStar)
                                break
                            }
                        }
                        i = text.index(after: i)
                    }
                    continue
                }
            }

            result.append(char)
            i = text.index(after: i)
        }

        return stripTrailingCommas(result)
    }

    private static func stripTrailingCommas(_ text: String) -> String {
        var result = ""
        var i = text.startIndex
        let end = text.endIndex

        while i < end {
            let char = text[i]

            if char == "\"" {
                let next = text.index(after: i)
                result.append(char)
                i = next
                while i < end {
                    let c = text[i]
                    result.append(c)
                    if c == "\\" {
                        i = text.index(after: i)
                        if i < end {
                            result.append(text[i])
                            i = text.index(after: i)
                        }
                        continue
                    }
                    if c == "\"" {
                        i = text.index(after: i)
                        break
                    }
                    i = text.index(after: i)
                }
                continue
            }

            if char == "," {
                var j = text.index(after: i)
                while j < end {
                    let c = text[j]
                    if c == " " || c == "\t" || c == "\n" || c == "\r" {
                        j = text.index(after: j)
                        continue
                    }
                    if c == "]" || c == "}" {
                        i = text.index(after: i)
                        break
                    }
                    break
                }
                if j >= end {
                    i = text.index(after: i)
                    continue
                }
                let afterComma = text.index(after: i)
                if afterComma < end {
                    let nextNonWhitespace = text[afterComma...].first { !$0.isWhitespace && $0 != "\n" && $0 != "\r" }
                    if nextNonWhitespace == "]" || nextNonWhitespace == "}" {
                        i = afterComma
                        continue
                    }
                }
                result.append(char)
                i = text.index(after: i)
                continue
            }

            result.append(char)
            i = text.index(after: i)
        }

        return result
    }

    static func containsJSONCSyntax(_ text: String) -> Bool {
        var i = text.startIndex
        let end = text.endIndex

        while i < end {
            let char = text[i]

            if char == "\"" {
                i = text.index(after: i)
                while i < end {
                    if text[i] == "\\" {
                        i = text.index(after: i)
                        if i < end { i = text.index(after: i) }
                        continue
                    }
                    if text[i] == "\"" {
                        i = text.index(after: i)
                        break
                    }
                    i = text.index(after: i)
                }
                continue
            }

            if char == "/" {
                let next = text.index(after: i)
                if next < end && (text[next] == "/" || text[next] == "*") {
                    return true
                }
            }

            if char == "," {
                var j = text.index(after: i)
                while j < end && (text[j] == " " || text[j] == "\t" || text[j] == "\n" || text[j] == "\r") {
                    j = text.index(after: j)
                }
                if j < end && (text[j] == "]" || text[j] == "}") {
                    return true
                }
                if j >= end {
                    return true
                }
            }

            i = text.index(after: i)
        }

        return false
    }
}
