import Foundation

// Generates Microsoft Edge Read-Aloud v2 Sec-MS-GEC tokens without external dependencies.
enum EdgeTTSDRM {
    static let trustedClientToken = "6A5AA1D4EAFF4E9FB37E23D68491D6F4"
    static let chromiumFullVersion = "143.0.3650.75"
    static let chromiumMajorVersion = "143"
    static let secMSGECVersion = "2-\(chromiumFullVersion)"

    private static let windowsEpochOffset: Double = 11_644_473_600

    private static let sha256Initial: [UInt32] = [
        0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
        0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19
    ]

    private static let sha256State: [UInt32] = [
        0xFD9FBEA2, 0x91243CE7, 0xBE499094, 0xCD2E1E0A,
        0x6C006F49, 0x04BD35AB, 0xFEB0A7E4, 0x03EFFBD2
    ]

    private static let sha256Schedule: [UInt32] = [
        0xEB24BF9E, 0x1558691F, 0xA0C09EE2, 0x0CFA32BA,
        0xA622EE8C, 0xD1DD9491, 0xC0DD25A0, 0xF9E70AB6,
        0xF0C31573, 0x7058CE4E, 0x7188E606, 0x00E5AB33,
        0xD258B060, 0x72766564
    ]

    private static let sha256RoundConstants: [UInt32] = [
        0x428A2F98, 0x71374491, 0xB5C0FBCF, 0xE9B5DBA5,
        0x3956C25B, 0x59F111F1, 0x923F82A4, 0xAB1C5ED5,
        0xD807AA98, 0x12835B01, 0x243185BE, 0x550C7DC3,
        0x72BE5D74, 0x80DEB1FE, 0x9BDC06A7, 0xC19BF174,
        0xE49B69C1, 0xEFBE4786, 0x0FC19DC6, 0x240CA1CC,
        0x2DE92C6F, 0x4A7484AA, 0x5CB0A9DC, 0x76F988DA,
        0x983E5152, 0xA831C66D, 0xB00327C8, 0xBF597FC7,
        0xC6E00BF3, 0xD5A79147, 0x06CA6351, 0x14292967,
        0x27B70A85, 0x2E1B2138, 0x4D2C6DFC, 0x53380D13,
        0x650A7354, 0x766A0ABB, 0x81C2C92E, 0x92722C85,
        0xA2BFE8A1, 0xA81A664B, 0xC24B8B70, 0xC76C51A3,
        0xD192E819, 0xD6990624, 0xF40E3585, 0x106AA070,
        0x19A4C116, 0x1E376C08, 0x2748774C, 0x34B0BCB5,
        0x391C0CB3, 0x4ED8AA4A, 0x5B9CCA4F, 0x682E6FF3,
        0x748F82EE, 0x78A5636F, 0x84C87814, 0x8CC70208,
        0x90BEFFFA, 0xA4506CEB, 0xBEF9A3F7, 0xC67178F2
    ]

    private static let sha256Adjustment: UInt32 = 0xC9DC06A7
    private static let sha256Sigma0Adjustment: UInt32 = 0x059C0B80
    private static let sha256Sigma1Adjustment: UInt32 = 0x000B92C0

    private static let cs64Coefficients: [(UInt32, UInt32)] = [
        (0xE82E91B1, 0xB32700D0), (0x44DE24C6, 0x88DFF51D),
        (0x3BEB65BC, 0x29514038), (0xC89C5933, 0xB328CBDF),
        (0x8D1EC211, 0xD405B4D5), (0x314EF5D5, 0x26E55F3C),
        (0xE92491B1, 0x607801C6), (0xF0A5B9D5, 0x82B2C1FB),
        (0x06064CF3, 0xFA51A3DA), (0xDA79FA60, 0x207CC464),
        (0xBED20560, 0x3C3C74F3), (0x89F9C9F8, 0xD2D14B61),
        (0x35FA38C6, 0xBB04A2C1), (0xCB49E3C6, 0xC5626167)
    ]

    static func generateToken(unixTimestamp: Double = Date().timeIntervalSince1970) -> String {
        var ticks = floor(unixTimestamp) + windowsEpochOffset
        ticks -= ticks.truncatingRemainder(dividingBy: 300)
        let ticks100ns = Int64(ticks) * 10_000_000
        let input = Array("\(ticks100ns)\(trustedClientToken)".utf8)

        let digest = sha256Digest(input)
        let (lo, hi) = cs64Digest(input, digest: digest)
        let csBytes = littleEndianBytes(lo) + littleEndianBytes(hi)
        return "\(hexUppercase(csBytes))-\(hexUppercase(digest))"
    }

    static func generateMUID() -> String {
        UUID().uuidString.replacingOccurrences(of: "-", with: "").uppercased()
    }

    static func edgeTimestampString(date: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE MMM dd yyyy HH:mm:ss 'GMT+0000 (Coordinated Universal Time)'"
        return formatter.string(from: date)
    }

    // MARK: - Modified SHA-256

    private static func sha256Digest(_ data: [UInt8]) -> [UInt8] {
        let totalLength = 57 + data.count
        var padded = Array(data[7...])
        padded.append(0x80)
        let zeroPadCount = ((55 - totalLength) % 64 + 64) % 64
        padded.append(contentsOf: repeatElement(UInt8(0), count: zeroPadCount))

        let bitLength = UInt64(totalLength) * 8
        for shift in stride(from: 56, through: 0, by: -8) {
            padded.append(UInt8((bitLength >> shift) & 0xFF))
        }

        var state = sha256InitialState(prefix: Array(data[0..<7]))
        for offset in stride(from: 0, to: padded.count, by: 64) {
            var words = bigEndianWords(padded, offset: offset, count: 16)
            expandSchedule(&words, from: 16)
            let working = runRounds(state, words: words, firstRound: 0)
            state = zip(state, working).map { $0 &+ $1 }
        }
        return state.flatMap(bigEndianBytes)
    }

    private static func sha256InitialState(prefix: [UInt8]) -> [UInt32] {
        var words = Array(repeating: UInt32(0), count: 14)
        words.append((UInt32(prefix[0]) << 16) | (UInt32(prefix[1]) << 8) | UInt32(prefix[2]))
        words.append(
            (UInt32(prefix[3]) << 24)
                | (UInt32(prefix[4]) << 16)
                | (UInt32(prefix[5]) << 8)
                | UInt32(prefix[6])
        )

        for i in 16..<30 {
            var value = sha256Schedule[i - 16]
            if i - 2 >= 14 {
                let s1 = sigma1(words[i - 2])
                value &+= (i == 16) ? (s1 ^ sha256Sigma1Adjustment) : s1
            }
            if i - 7 >= 14 {
                value &+= words[i - 7]
            }
            if i - 15 >= 14 {
                let s0 = sigma0(words[i - 15])
                value &+= (i == 29) ? (s0 ^ sha256Sigma0Adjustment) : s0
            }
            words.append(value)
        }

        let w30 = sigma1(words[28]) &+ words[23] &+ sigma0(words[15]) &+ words[14]
            &+ sha256Adjustment &- sha256RoundConstants[14]
        words.append(w30)
        expandSchedule(&words, from: 31)

        let working = runRounds(sha256State, words: words, firstRound: 14)
        return zip(sha256Initial, working).map { $0 &+ $1 }
    }

    private static func expandSchedule(_ words: inout [UInt32], from start: Int) {
        words.reserveCapacity(64)
        for i in start..<64 {
            let next = sigma1(words[i - 2]) &+ words[i - 7] &+ sigma0(words[i - 15]) &+ words[i - 16]
            words.append(next)
        }
    }

    private static func runRounds(_ state: [UInt32], words: [UInt32], firstRound: Int) -> [UInt32] {
        var (a, b, c, d, e, f, g, h) = (
            state[0], state[1], state[2], state[3],
            state[4], state[5], state[6], state[7]
        )
        for i in firstRound..<64 {
            let k = (firstRound == 14 && i == 14) ? sha256Adjustment : sha256RoundConstants[i]
            let s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)
            let ch = g ^ (e & (f ^ g))
            let t1 = h &+ s1 &+ ch &+ k &+ words[i]
            let s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)
            let maj = (a & b) | (c & (a | b))
            let t2 = s0 &+ maj

            h = g; g = f; f = e; e = d &+ t1
            d = c; c = b; b = a; a = t1 &+ t2
        }
        return [a, b, c, d, e, f, g, h]
    }

    // MARK: - CS64 Digest

    private static func cs64Digest(_ data: [UInt8], digest: [UInt8]) -> (UInt32, UInt32) {
        let keyA = readLittleEndianWord(digest, at: 0) | 1
        let keyB = readLittleEndianWord(digest, at: 4) | 1
        let factorA = keyA &* 0x82893933
        let factorB = keyB &* 0x82893933

        var terms = cs64Coefficients.enumerated().map { idx, pair in
            pair.0 &* (idx.isMultiple(of: 2) ? factorA : factorB)
        }
        var offsets = cs64Coefficients.map(\.1)

        let inputWords = paddedLittleEndianWords([0] + data)
        for (i, word) in inputWords.enumerated() {
            var term = word &* (i.isMultiple(of: 2) ? keyA : keyB)
            var offset = rol16(word) &* (i.isMultiple(of: 2) ? 0xEF0569FB : 0xC31713DB)
            if i == 0 {
                term &+= 0xF2F90B1A &* factorA
                offset &+= 0x0B1A0000
            }
            terms.append(term)
            offsets.append(offset)
        }

        var swapAcc: UInt32 = 0
        var swapLast: UInt32 = 0
        var state: UInt32 = 0
        var acc: UInt32 = 0

        for i in stride(from: 0, to: terms.count, by: 2) {
            let x = terms[i]
            let y = terms[i + 1]

            let q0 = rol16(offsets[i] &+ x) &* 0x76F50F34
            swapAcc &+= (rol16(q0) &* 0xC3EFEA97) &+ q0
            let q1 = rol16(offsets[i + 1] &+ y) &* 0x1881CE3C
            swapLast = (rol16(q1) &* 0x35BD1EC9) &+ q1
            swapAcc &+= swapLast

            state = (state &* keyA) &+ x
            state = rol16(state) &* 0xCF98B111
            state = rol16(state) &* 0x87085B9F
            state = rol16(state) &* 0x12CEB96D
            state = rol16(state) &* 0x257E1D83
            acc &+= state

            var t = (state &* keyB) &+ y
            t = rol16(t) &* 0xA27416F5
            t = rol16(t) &* 0xD38396FF
            state = rol16(rol16(t) &* 0x7C932B89) &* 0xBFA49F69
            acc &+= state
        }

        return (swapLast ^ state, swapAcc ^ acc)
    }

    // MARK: - Bitwise & Byte Helpers

    private static func rotr(_ x: UInt32, _ n: UInt32) -> UInt32 { (x >> n) | (x << (32 - n)) }
    private static func rol16(_ x: UInt32) -> UInt32 { (x << 16) | (x >> 16) }
    private static func sigma0(_ x: UInt32) -> UInt32 { rotr(x, 7) ^ rotr(x, 18) ^ (x >> 3) }
    private static func sigma1(_ x: UInt32) -> UInt32 { rotr(x, 17) ^ rotr(x, 19) ^ (x >> 10) }

    private static func readLittleEndianWord(_ bytes: [UInt8], at offset: Int) -> UInt32 {
        UInt32(bytes[offset])
            | (UInt32(bytes[offset + 1]) << 8)
            | (UInt32(bytes[offset + 2]) << 16)
            | (UInt32(bytes[offset + 3]) << 24)
    }

    private static func paddedLittleEndianWords(_ bytes: [UInt8]) -> [UInt32] {
        var padded = bytes
        while !padded.count.isMultiple(of: 4) { padded.append(0) }
        var words: [UInt32] = []
        words.reserveCapacity(padded.count / 4 + 1)
        for i in stride(from: 0, to: padded.count, by: 4) {
            words.append(readLittleEndianWord(padded, at: i))
        }
        if !words.count.isMultiple(of: 2) { words.append(0) }
        return words
    }

    private static func bigEndianWords(_ bytes: [UInt8], offset: Int, count: Int) -> [UInt32] {
        var words: [UInt32] = []
        words.reserveCapacity(64)
        for j in 0..<count {
            let idx = offset + j * 4
            let word = (UInt32(bytes[idx]) << 24)
                | (UInt32(bytes[idx + 1]) << 16)
                | (UInt32(bytes[idx + 2]) << 8)
                | UInt32(bytes[idx + 3])
            words.append(word)
        }
        return words
    }

    private static func bigEndianBytes(_ value: UInt32) -> [UInt8] {
        [
            UInt8((value >> 24) & 0xFF),
            UInt8((value >> 16) & 0xFF),
            UInt8((value >> 8) & 0xFF),
            UInt8(value & 0xFF)
        ]
    }

    private static func littleEndianBytes(_ value: UInt32) -> [UInt8] {
        [
            UInt8(value & 0xFF),
            UInt8((value >> 8) & 0xFF),
            UInt8((value >> 16) & 0xFF),
            UInt8((value >> 24) & 0xFF)
        ]
    }

    private static func hexUppercase(_ bytes: [UInt8]) -> String {
        bytes.map { String(format: "%02X", $0) }.joined()
    }
}
