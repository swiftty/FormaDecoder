import Testing
import Foundation
@testable import FormaDecoder

private let errorMarker: Character = "↳"

func expectedLocation(markedBy annotated: String) -> ErrorLocation? {
    let marker = String(errorMarker)
    guard let markerRange = annotated.range(of: marker) else {
        return nil
    }

    let input = annotated.replacingOccurrences(of: marker, with: "")
    let cursor = annotated[..<markerRange.lowerBound].utf8.count
    let location = Source(string: input).location(at: .zero.incremented(by: cursor))
    return ErrorLocation(line: location.line, column: location.column)
}

@Test
func `test expectedLocation handles CRLF as a single line break`() {
    let annotated = "a\r\nb↳c\r\nd"
    let expected = expectedLocation(markedBy: annotated)

    // The marker is after 'b' on the second line, and CRLF counts as one line break.
    #expect(expected?.line == 2)
    #expect(expected?.column == 2)
}
