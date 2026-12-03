extension UInt8 {
    /// "\r" CARRIAGE RETURN
    @usableFromInline static let _return = UInt8(ascii: "\r")
    /// "\n" LINE FEED
    @usableFromInline static let _newline = UInt8(ascii: "\n")
    @usableFromInline static let _tab = UInt8(ascii: "\t")
    /// "\v" "\u{000B}"
    @usableFromInline static let _verticalTab = UInt8(ascii: "\u{000B}")

    @usableFromInline static let _minus = UInt8(ascii: "-")
    @usableFromInline static let _plus = UInt8(ascii: "+")

    @usableFromInline static let _0 = UInt8(ascii: "0")
    @usableFromInline static let _1 = UInt8(ascii: "1")
    @usableFromInline static let _9 = UInt8(ascii: "9")

    @usableFromInline static let _a = UInt8(ascii: "a")
    @usableFromInline static let _e = UInt8(ascii: "e")
    @usableFromInline static let _f = UInt8(ascii: "f")
    @usableFromInline static let _x = UInt8(ascii: "x")

    @usableFromInline static let _A = UInt8(ascii: "A")
    @usableFromInline static let _E = UInt8(ascii: "E")
    @usableFromInline static let _F = UInt8(ascii: "F")
    @usableFromInline static let _I = UInt8(ascii: "I")
    @usableFromInline static let _N = UInt8(ascii: "N")
    @usableFromInline static let _X = UInt8(ascii: "X")

    @usableFromInline static let _dot = UInt8(ascii: ".")

    @usableFromInline static let _doubleQuote = UInt8(ascii: "\"")
    @usableFromInline static let _singleQuote = UInt8(ascii: "'")

    @usableFromInline static let _backSlash = UInt8(ascii: "\\")

    @usableFromInline static let _slash = UInt8(ascii: "/")

    @usableFromInline
    var _hexDigitValue: UInt8? {
        if UInt8._0 <= self && self <= UInt8._9 {
            return self - ._0
        }
        if UInt8._a <= self && self <= UInt8._f {
            return self - ._a + 10
        }
        if UInt8._A <= self && self <= UInt8._F {
            return self - ._A + 10
        }
        return nil
    }
}
