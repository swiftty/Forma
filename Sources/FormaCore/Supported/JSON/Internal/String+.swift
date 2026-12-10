#if SupportJSON
    import Foundation

    extension String {
        @usableFromInline
        func lowerCamelCaseFromSnakeCase() -> String {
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
