#if SupportJSON
    import Foundation

    extension String {
        @usableFromInline
        func lowerCamelCaseFromSnakeCase() -> String {
            // Fast path: check if there are any underscores at all
            // If no underscores, return as-is (already camelCase)
            if !self.contains("_") {
                return self
            }

            // Check for non-ASCII characters - use Unicode implementation if needed
            for i in self.utf8.indices where self.utf8[i] > 127 {
                return lowerCamelCaseFromSnakeCaseUnicode()
            }

            // Fast ASCII path: use the original implementation but with early exit
            // for keys without leading underscores
            let first = self.firstIndex { $0 == "_" }
            guard let underscoreIndex = first else {
                return self
            }

            // If underscore is at position 0, use Unicode implementation
            if underscoreIndex == self.startIndex {
                return lowerCamelCaseFromSnakeCaseUnicode()
            }

            // Simple fast path: just remove underscores and capitalize the next char
            // This handles the common case of "is_active" -> "isActive"
            var result = ""
            result.reserveCapacity(self.utf8.count)

            var capitalizeNext = false
            for ch in self {
                if ch == "_" {
                    capitalizeNext = true
                    continue
                }

                if capitalizeNext {
                    if ch >= "a" && ch <= "z" {
                        result.append(ch.uppercased())
                    } else if ch >= "A" && ch <= "Z" {
                        result.append(ch)  // already uppercase, keep as-is
                    } else {
                        result.append(ch)
                    }
                    capitalizeNext = false
                } else {
                    // Lowercase subsequent uppercase letters
                    if ch >= "A" && ch <= "Z" {
                        result.append(ch.lowercased())
                    } else {
                        result.append(ch)
                    }
                }
            }

            return result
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
