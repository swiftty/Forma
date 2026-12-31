#if SupportJSON
    import Foundation
    import FormaCore

    /// Converts an ASCII snake_case key in `buffer` to lowerCamelCase in place.
    ///
    /// Returns `nil` for non-ASCII keys so the caller can fall back to the
    /// Unicode-aware `String` implementation.
    @inlinable
    @inline(always)
    func lowerCamelCaseBytes(in buffer: UnsafeMutableRawBufferPointer, count: Int) -> Int? {
        let base = buffer.baseAddress!.assumingMemoryBound(to: UInt8.self)
        for index in 0..<count where base[index] >= 0x80 {
            return nil
        }

        var first = 0
        while first < count, base[first] == ._underscore {
            first += 1
        }
        guard first < count else { return count }

        var last = count - 1
        while last > first, base[last] == ._underscore {
            last -= 1
        }

        var out = first
        var isFirstPart = true
        var partStart = first
        var atWordStart = true
        for index in first...last {
            let byte = base[index]
            if byte == ._underscore {
                if index > partStart {
                    isFirstPart = false
                }
                partStart = index + 1
                atWordStart = true
                continue
            }

            var output = byte
            if isFirstPart {
                // The first component is copied verbatim.
            } else if (._A <= byte && byte <= ._Z) || (._a <= byte && byte <= ._z) {
                if atWordStart {
                    output = byte >= ._a ? byte - 0x20 : byte
                } else {
                    output = (byte >= ._A && byte <= ._Z) ? byte + 0x20 : byte
                }
                atWordStart = false
            } else {
                atWordStart = true
            }
            base[out] = output
            out += 1
        }

        for index in (last + 1)..<count {
            base[out] = base[index]
            out += 1
        }
        return out
    }

    extension String {
        @usableFromInline
        func lowerCamelCaseFromSnakeCase() -> String {
            let bytes = utf8Span.span.bytes
            let count = bytes.byteCount

            // Non-ASCII keys need the Unicode-aware implementation below;
            // ASCII keys are the common case and are converted byte by byte.
            for index in 0..<count where !bytes[index].isASCIIRange {
                return lowerCamelCaseFromSnakeCaseUnicode()
            }

            var first = 0
            while first < count, bytes[first] == ._underscore {
                first += 1
            }
            guard first < count else {
                return self
            }

            var last = count - 1
            while last > first, bytes[last] == ._underscore {
                last -= 1
            }

            var middleLength = 0
            for index in first...last where bytes[index] != ._underscore {
                middleLength += 1
            }
            let total = first + middleLength + (count - 1 - last)

            return String(unsafeUninitializedCapacity: total) { buffer in
                var out = 0
                for index in 0..<first {
                    buffer[out] = bytes[index]
                    out += 1
                }

                // The first component is copied verbatim; later components
                // are capitalized word by word, like `String.capitalized`.
                var isFirstPart = true
                var partStart = first
                var atWordStart = true
                for index in first...last {
                    let byte = bytes[index]
                    if byte == ._underscore {
                        if index > partStart {
                            isFirstPart = false
                        }
                        partStart = index + 1
                        atWordStart = true
                        continue
                    }

                    if isFirstPart {
                        buffer[out] = byte
                    } else if (byte >= ._A && byte <= ._Z) || (byte >= ._a && byte <= ._z) {
                        if atWordStart {
                            buffer[out] = (byte >= ._a && byte <= ._z) ? byte - 0x20 : byte
                        } else {
                            buffer[out] = (byte >= ._A && byte <= ._Z) ? byte + 0x20 : byte
                        }
                        atWordStart = false
                    } else {
                        buffer[out] = byte
                        atWordStart = true
                    }
                    out += 1
                }

                for index in (last + 1)..<count {
                    buffer[out] = bytes[index]
                    out += 1
                }
                return out
            }
        }

        private func lowerCamelCaseFromSnakeCaseUnicode() -> String {
            guard let firstNonUnderscore = self.firstIndex(where: { $0 != "_" }) else {
                return self
            }

            var lastNonUnderscore = self.index(before: self.endIndex)
            while lastNonUnderscore > firstNonUnderscore, self[lastNonUnderscore] == "_" {
                lastNonUnderscore = self.index(before: lastNonUnderscore)
            }

            let camelCase = self[firstNonUnderscore...lastNonUnderscore]
                .split(separator: "_")
                .enumerated()
                .map { index, part in
                    index == 0 ? String(part) : part.capitalized
                }
                .joined()

            let leadingUnderscores = self[..<firstNonUnderscore]
            let trailingUnderscores = self[self.index(after: lastNonUnderscore)...]
            return leadingUnderscores + camelCase + trailingUnderscores
        }

        /// The inverse of ``lowerCamelCaseFromSnakeCase()``.
        ///
        /// Leading and trailing underscores are preserved, and every uppercase
        /// letter is lowercased and prefixed with an underscore.
        @usableFromInline
        func lowerSnakeCaseFromLowerCamelCase() -> String {
            guard let firstNonUnderscore = self.firstIndex(where: { $0 != "_" }) else {
                return self
            }

            var lastNonUnderscore = self.index(before: self.endIndex)
            while lastNonUnderscore > firstNonUnderscore, self[lastNonUnderscore] == "_" {
                lastNonUnderscore = self.index(before: lastNonUnderscore)
            }

            var snakeCase = ""
            for character in self[firstNonUnderscore...lastNonUnderscore] {
                if character.isUppercase {
                    snakeCase.append("_")
                    snakeCase.append(contentsOf: character.lowercased())
                } else {
                    snakeCase.append(character)
                }
            }

            let leadingUnderscores = self[..<firstNonUnderscore]
            let trailingUnderscores = self[self.index(after: lastNonUnderscore)...]
            return leadingUnderscores + snakeCase + trailingUnderscores
        }
    }
#endif
