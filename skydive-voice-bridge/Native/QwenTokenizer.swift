import Foundation

/// Byte-level BPE for the bundled Qwen3 TTS Qwen2 vocabulary.
final class QwenTokenizer: @unchecked Sendable {
    private struct Pair: Hashable {
        let left: Int
        let right: Int
    }
    private struct Configuration: Decodable {
        struct Token: Decodable { let content: String }
        let added_tokens_decoder: [String: Token]
    }
    private let bytes: [Int]
    private let merges: [Pair: Int]
    private let added: [String: Int]
    private let specialPattern: NSRegularExpression
    private let piecePattern: NSRegularExpression

    init(directory: URL) throws {
        func read(_ name: String) throws -> Data {
            try Data(contentsOf: directory.appendingPathComponent(name))
        }
        let decoder = JSONDecoder()
        let config = try decoder.decode(Configuration.self, from: read("tokenizer_config.json"))
        let invalid = CocoaError(.fileReadCorruptFile)
        var tokens = [String: Int]()
        for (key, token) in config.added_tokens_decoder {
            guard let id = Int(key), !token.content.isEmpty else { throw invalid }
            tokens[token.content] = id
        }
        guard !tokens.isEmpty else { throw invalid }
        added = tokens
        let alternatives = tokens.keys.sorted { $0.count > $1.count }
            .map(NSRegularExpression.escapedPattern(for:))
        specialPattern = try NSRegularExpression(pattern: alternatives.joined(separator: "|"))
        piecePattern = try NSRegularExpression(
            pattern: #"(?i:'s|'t|'re|'ve|'m|'ll|'d)|[^\r\n\p{L}\p{N}]?\p{L}+|\p{N}| ?[^\s\p{L}\p{N}]+[\r\n]*|\s*[\r\n]+|\s+(?!\S)|\s+"#
        )

        let vocab = try decoder.decode([String: Int].self, from: read("vocab.json"))
        // GPT-2 byte alphabet maps control and space bytes above Latin-1.
        var next = 256
        bytes = try (0...255).map { byte in
            let visible = (33...126).contains(byte) || (161...172).contains(byte) || byte >= 174
            let scalar = visible ? byte : next
            if !visible { next += 1 }
            guard let id = vocab[String(UnicodeScalar(scalar)!)] else { throw invalid }
            return id
        }

        var rules = [Pair: Int]()
        rules.reserveCapacity(vocab.count)
        let lines = try String(contentsOf: directory.appendingPathComponent("merges.txt"), encoding: .utf8)
        for line in lines.split(separator: "\n") {
            if line.hasPrefix("#version:") { continue }
            let parts = line.split(separator: " ")
            // In this vocabulary merge rank equals the output ID minus 256.
            guard parts.count == 2, let left = vocab[String(parts[0])],
                  let right = vocab[String(parts[1])], let id = vocab[parts.joined()],
                  id == rules.count + 256 else { throw invalid }
            rules[Pair(left: left, right: right)] = id
        }
        guard rules.count + 256 == vocab.count else { throw invalid }
        merges = rules
    }

    func encode(text: String) -> [Int] {
        var output = [Int]()
        let source = text as NSString
        func appendPlain(_ range: NSRange) {
            guard range.length > 0 else { return }
            let plain = source.substring(with: range).precomposedStringWithCanonicalMapping
            let string = plain as NSString
            for match in piecePattern.matches(in: plain, range: NSRange(location: 0, length: string.length)) {
                let piece = string.substring(with: match.range)
                output.append(contentsOf: encodePiece(piece))
            }
        }
        var cursor = 0
        for match in specialPattern.matches(in: text, range: NSRange(location: 0, length: source.length)) {
            appendPlain(NSRange(location: cursor, length: match.range.location - cursor))
            output.append(added[source.substring(with: match.range)]!)
            cursor = NSMaxRange(match.range)
        }
        appendPlain(NSRange(location: cursor, length: source.length - cursor))
        return output
    }

    private func encodePiece(_ piece: String) -> [Int] {
        var ids = piece.utf8.map { bytes[Int($0)] }
        while ids.count > 1 {
            var best = Int.max
            var index = 0
            for i in 1..<ids.count {
                if let id = merges[Pair(left: ids[i - 1], right: ids[i])], id < best {
                    best = id
                    index = i
                }
            }
            guard best != Int.max else { break }
            ids[index - 1] = best
            ids.remove(at: index)
        }
        return ids
    }
}
