import Foundation

struct DiffSegment: Equatable {
    enum Kind: Equatable {
        case unchanged
        case inserted
        case removed
    }

    let kind: Kind
    let text: String
}

enum WordDiff {
    /// Words and whitespace runs are tokens; CJK characters are tokens on their own since they carry no spaces.
    static func tokenize(_ text: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var currentIsSpace: Bool?

        for character in text {
            if isCJK(character) {
                if !current.isEmpty { tokens.append(current) }
                tokens.append(String(character))
                current = ""
                currentIsSpace = nil
                continue
            }
            let isSpace = character.isWhitespace
            if let currentIsSpace, currentIsSpace != isSpace, !current.isEmpty {
                tokens.append(current)
                current = ""
            }
            current.append(character)
            currentIsSpace = isSpace
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }

    static func diff(_ original: String, _ revised: String) -> [DiffSegment] {
        let old = tokenize(original)
        let new = tokenize(revised)
        let changes = new.difference(from: old)

        var removed = Set<Int>()
        var inserted = Set<Int>()
        for change in changes {
            switch change {
            case .remove(let offset, _, _): removed.insert(offset)
            case .insert(let offset, _, _): inserted.insert(offset)
            }
        }

        var segments: [DiffSegment] = []
        func append(_ kind: DiffSegment.Kind, _ text: String) {
            if let last = segments.last, last.kind == kind {
                segments[segments.count - 1] = DiffSegment(kind: kind, text: last.text + text)
            } else {
                segments.append(DiffSegment(kind: kind, text: text))
            }
        }

        var i = 0
        var j = 0
        while i < old.count || j < new.count {
            if i < old.count, removed.contains(i) {
                append(.removed, old[i])
                i += 1
            } else if j < new.count, inserted.contains(j) {
                append(.inserted, new[j])
                j += 1
            } else {
                append(.unchanged, new[j])
                i += 1
                j += 1
            }
        }
        return segments
    }

    private static func isCJK(_ character: Character) -> Bool {
        guard let scalar = character.unicodeScalars.first else { return false }
        switch scalar.value {
        case 0x3040...0x30FF, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, 0xFF66...0xFF9F, 0x3000...0x303F, 0xFF01...0xFF60:
            return true
        default:
            return false
        }
    }
}
