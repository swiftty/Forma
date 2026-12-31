#if SupportJSON
    import FormaCore

    extension UInt8 {
        @usableFromInline static let _sp = UInt8(ascii: " ")
        /// "\r" CARRIAGE RETURN
        @usableFromInline static let _return = UInt8(ascii: "\r")
        /// "\n" LINE FEED
        @usableFromInline static let _newline = UInt8(ascii: "\n")
        @usableFromInline static let _formFeed = 0x0C as UInt8
        @usableFromInline static let _tab = UInt8(ascii: "\t")
        /// "\v" "\u{000B}"
        @usableFromInline static let _verticalTab = UInt8(ascii: "\u{000B}")

        @usableFromInline static let _minus = UInt8(ascii: "-")
        @usableFromInline static let _plus = UInt8(ascii: "+")

        @usableFromInline static let _0 = UInt8(ascii: "0")
        @usableFromInline static let _1 = UInt8(ascii: "1")
        @usableFromInline static let _9 = UInt8(ascii: "9")

        @usableFromInline static let _a = UInt8(ascii: "a")
        @usableFromInline static let _z = UInt8(ascii: "z")
        @usableFromInline static let _dollar = UInt8(ascii: "$")
        @usableFromInline static let _underscore = UInt8(ascii: "_")
        @usableFromInline static let _e = UInt8(ascii: "e")
        @usableFromInline static let _f = UInt8(ascii: "f")
        @usableFromInline static let _x = UInt8(ascii: "x")

        @usableFromInline static let _A = UInt8(ascii: "A")
        @usableFromInline static let _Z = UInt8(ascii: "Z")
        @usableFromInline static let _E = UInt8(ascii: "E")
        @usableFromInline static let _F = UInt8(ascii: "F")
        @usableFromInline static let _I = UInt8(ascii: "I")
        @usableFromInline static let _N = UInt8(ascii: "N")
        @usableFromInline static let _X = UInt8(ascii: "X")
        @usableFromInline static let _uppercaseT = UInt8(ascii: "T")
        @usableFromInline static let _lowercaseT = UInt8(ascii: "t")

        @usableFromInline static let _dot = UInt8(ascii: ".")

        @usableFromInline static let _doubleQuote = UInt8(ascii: "\"")
        @usableFromInline static let _singleQuote = UInt8(ascii: "'")

        @usableFromInline static let _backSlash = UInt8(ascii: "\\")

        @usableFromInline static let _slash = UInt8(ascii: "/")
        @usableFromInline static let _asterisk = UInt8(ascii: "*")

        @usableFromInline static let _comma = UInt8(ascii: ",")
        @usableFromInline static let _colon = UInt8(ascii: ":")
        @usableFromInline static let _leftBracket = UInt8(ascii: "[")
        @usableFromInline static let _rightBracket = UInt8(ascii: "]")
        @usableFromInline static let _leftBrace = UInt8(ascii: "{")
        @usableFromInline static let _rightBrace = UInt8(ascii: "}")

        @inlinable
        @inline(always)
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

        /// Whether the byte can start an ASCII identifier.
        @inlinable
        @inline(always)
        var isASCIIIdentifierStart: Bool {
            self == ._dollar || self == ._underscore
                || (self >= ._A && self <= ._Z)
                || (self >= ._a && self <= ._z)
        }

        /// Whether the byte can continue an ASCII identifier.
        @inlinable
        @inline(always)
        var isASCIIIdentifierPart: Bool {
            isASCIIIdentifierStart || (self >= ._0 && self <= ._9)
        }

        @inlinable
        @inline(always)
        var isASCIIRange: Bool {
            self < 0x80
        }

        /// Whether the byte is JSON whitespace that occupies a single byte.
        @inlinable
        @inline(always)
        var isJSONWhitespace: Bool {
            // Space, tab, line feed, vertical tab, form feed and carriage return.
            self == ._sp || (self >= ._tab && self <= ._return)
        }
    }
#endif
