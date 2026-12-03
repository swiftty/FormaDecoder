extension Unicode.Scalar {
    /// " " SPACE
    @usableFromInline static let _space: Unicode.Scalar = " "
    /// "\r" CARRIAGE RETURN
    @usableFromInline static let _return: Unicode.Scalar = "\r"
    /// "\n" LINE FEED
    @usableFromInline static let _newline: Unicode.Scalar = "\n"
    @usableFromInline static let _tab: Unicode.Scalar = "\t"
    /// "\v" "\u{000B}"
    @usableFromInline static let _verticalTab: Unicode.Scalar = "\u{000B}"
    /// "\f" "\u{000C}"
    @usableFromInline static let _formFeed: Unicode.Scalar = "\u{000C}"

    @usableFromInline static let _minus: Unicode.Scalar = "-"
    @usableFromInline static let _plus: Unicode.Scalar = "+"

    @usableFromInline static let _0: Unicode.Scalar = "0"
    @usableFromInline static let _1: Unicode.Scalar = "1"
    @usableFromInline static let _9: Unicode.Scalar = "9"
    @usableFromInline static let _asciiNumbers = Unicode.Scalar._0..._9

    @usableFromInline static let _a: Unicode.Scalar = "a"
    @usableFromInline static let _b: Unicode.Scalar = "b"
    @usableFromInline static let _e: Unicode.Scalar = "e"
    @usableFromInline static let _f: Unicode.Scalar = "f"
    @usableFromInline static let _n: Unicode.Scalar = "n"
    @usableFromInline static let _r: Unicode.Scalar = "r"
    @usableFromInline static let _t: Unicode.Scalar = "t"
    @usableFromInline static let _u: Unicode.Scalar = "u"
    @usableFromInline static let _v: Unicode.Scalar = "v"
    @usableFromInline static let _x: Unicode.Scalar = "x"

    @usableFromInline static let _A: Unicode.Scalar = "A"
    @usableFromInline static let _E: Unicode.Scalar = "E"
    @usableFromInline static let _F: Unicode.Scalar = "F"
    @usableFromInline static let _I: Unicode.Scalar = "I"
    @usableFromInline static let _N: Unicode.Scalar = "N"
    @usableFromInline static let _X: Unicode.Scalar = "X"

    @usableFromInline static let _dot: Unicode.Scalar = "."

    @usableFromInline static let _doubleQuote: Unicode.Scalar = "\""
    @usableFromInline static let _singleQuote: Unicode.Scalar = "'"

    @usableFromInline static let _backSlash: Unicode.Scalar = "\\"

    @usableFromInline static let _slash: Unicode.Scalar = "/"
    @usableFromInline static let _asterisk: Unicode.Scalar = "*"

    @usableFromInline static let _comma: Unicode.Scalar = ","
    @usableFromInline static let _colon: Unicode.Scalar = ":"
    @usableFromInline static let _leftBracket: Unicode.Scalar = "["
    @usableFromInline static let _rightBracket: Unicode.Scalar = "]"
    @usableFromInline static let _leftBrace: Unicode.Scalar = "{"
    @usableFromInline static let _rightBrace: Unicode.Scalar = "}"

    @usableFromInline static let _dollar: Unicode.Scalar = "$"
    @usableFromInline static let _underscore: Unicode.Scalar = "_"

    @usableFromInline static let _zeroWidthJoiner: Unicode.Scalar = "\u{200C}"
    @usableFromInline static let _zeroWidthNonJoiner: Unicode.Scalar = "\u{200D}"

    @usableFromInline static let _noBreakSpace: Unicode.Scalar = "\u{00A0}"
    @usableFromInline static let _oghamSpaceMark: Unicode.Scalar = "\u{1680}"
    @usableFromInline static let _enQuad: Unicode.Scalar = "\u{2000}"
    @usableFromInline static let _hairSpace: Unicode.Scalar = "\u{200A}"
    @usableFromInline static let _lineSeparator: Unicode.Scalar = "\u{2028}"
    @usableFromInline static let _paragraphSeparator: Unicode.Scalar = "\u{2029}"
    @usableFromInline static let _narrowNoBreakSpace: Unicode.Scalar = "\u{202F}"
    @usableFromInline static let _mediumMathematicalSpace: Unicode.Scalar = "\u{205F}"
    @usableFromInline static let _ideographicSpace: Unicode.Scalar = "\u{3000}"
    @usableFromInline static let _zeroWidthNoBreakSpace: Unicode.Scalar = "\u{FEFF}"
}
