/// A comma or semicolon separated file whose first row names the columns.
struct CSVTable: Sequence {
    struct Row {
        /// Line in the file where the row starts, counted from 1.
        let number: Int
        /// The row as written.
        let text: String
        fileprivate let columns: [String: Int]
        fileprivate let width: Int
        fileprivate let fields: [String]

        /// The first column that exists and is not empty.
        subscript(names: String...) -> String? {
            for name in names {
                guard let index = columns[name], index < fields.count else { continue }
                let value = fields[index].trimmed
                if !value.isEmpty { return value }
            }
            return nil
        }

        /// More or fewer fields than columns, so nobody knows what is what. Empty ones at the end do not hurt.
        var isBroken: Bool { fields.count < width || fields.dropFirst(width).contains { !$0.isEmpty } }
    }

    /// Lowercased names and their position.
    let columns: [String: Int]
    private let width: Int
    private let reader: CSVReader

    init(_ text: String) {
        var reader = CSVReader(text)
        let header = reader.next()?.fields ?? []
        columns = Dictionary(header.enumerated().map { ($1.trimmed.lowercased(), $0) }) { first, _ in first }
        width = header.count
        self.reader = reader
    }

    func has(_ names: String...) -> Bool {
        names.allSatisfy { columns[$0] != nil }
    }

    func makeIterator() -> AnyIterator<Row> {
        var reader = self.reader
        return AnyIterator {
            reader.next().map {
                Row(number: $0.number, text: $0.text, columns: columns, width: width, fields: $0.fields)
            }
        }
    }
}

/// Splits a file into rows and fields. Quoted fields can contain separators, line breaks and doubled quotes.
struct CSVReader: IteratorProtocol {
    private static let quote = UInt8(ascii: "\"")
    private static let lineFeed = UInt8(ascii: "\n")
    private static let carriageReturn = UInt8(ascii: "\r")

    private let bytes: [UInt8]
    private let separator: UInt8
    private var position: Int
    private var line = 1

    /// The separator is the one that appears more often in the first line.
    init(_ text: String) {
        bytes = Array(text.utf8)
        position = bytes.starts(with: [0xEF, 0xBB, 0xBF]) ? 3 : 0
        let header = bytes[position...].prefix { $0 != Self.lineFeed && $0 != Self.carriageReturn }
        let semicolons = header.count { $0 == UInt8(ascii: ";") }
        let commas = header.count { $0 == UInt8(ascii: ",") }
        separator = UInt8(ascii: semicolons > commas ? ";" : ",")
    }

    /// The next row that is not empty.
    mutating func next() -> (number: Int, text: String, fields: [String])? {
        while position < bytes.count, isLineBreak(at: position) { advance() }
        guard position < bytes.count else { return nil }

        let start = position
        let number = line
        var fields: [String] = []
        var field: [UInt8] = []
        var isQuoted = false
        while position < bytes.count {
            let byte = bytes[position]
            if byte == Self.quote, isQuoted || field.isEmpty {
                if isQuoted, position + 1 < bytes.count, bytes[position + 1] == Self.quote {
                    field.append(byte)
                    advance()
                } else {
                    isQuoted.toggle()
                }
            } else if isQuoted {
                field.append(byte)
            } else if byte == separator {
                fields.append(String(decoding: field, as: UTF8.self))
                field = []
            } else if isLineBreak(at: position) {
                break
            } else {
                field.append(byte)
            }
            advance()
        }
        fields.append(String(decoding: field, as: UTF8.self))
        return (number, String(decoding: bytes[start..<position], as: UTF8.self), fields)
    }

    private func isLineBreak(at index: Int) -> Bool {
        bytes[index] == Self.lineFeed || bytes[index] == Self.carriageReturn
    }

    /// One byte further. "\r\n" counts as one line break.
    private mutating func advance() {
        let isPair = bytes[position] == Self.carriageReturn && position + 1 < bytes.count
            && bytes[position + 1] == Self.lineFeed
        if isLineBreak(at: position), !isPair { line += 1 }
        position += 1
    }
}

extension StringProtocol {
    /// Without spaces and line breaks at both ends.
    var trimmed: String {
        guard let first = firstIndex(where: { !$0.isWhitespace }), let last = lastIndex(where: { !$0.isWhitespace })
        else { return "" }
        return String(self[first...last])
    }
}
