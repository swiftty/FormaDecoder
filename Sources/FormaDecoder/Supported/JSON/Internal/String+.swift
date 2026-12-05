import Foundation

extension String {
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
}
