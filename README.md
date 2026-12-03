# FormaDecoder

A JSON and JSON5 decoder for Swift. It provides a `Decodable` protocol and a `@Decodable`
macro, with a borrowing-based design that avoids unnecessary copies.

## Installation

Add the package as a Swift Package Manager dependency. The product name is `FormaDecoder`.

```swift
// Package.swift
dependencies: [
    .package(url: "https://github.com/swiftty/FormaDecoder.git", from: "0.1.0"),
],
targets: [
    .target(
        name: "MyApp",
        dependencies: [
            .product(name: "FormaDecoder", package: "JSONReader"),
        ]
    ),
]
```

Adjust the package reference to match how you added the dependency.

## Quick Start

Import `FormaDecoderMacros` to use the macro.

```swift
import Foundation
import FormaDecoderMacros

@Decodable
struct User {
    let id: Int
    let name: String
    let tags: [String]
}

let data = Data(#"{"id": 1, "name": "swift", "tags": ["a", "b"]}"#.utf8)
let user = try JSONDecoder().decode(User.self, from: data)
```

JSON5 input works without any extra configuration.

```swift
let data = Data(#"""
{
    // line comment
    id: 0x2a,
    name: 'swift',
    tags: ['a', 'b',],
}
"""#.utf8)

let user = try JSONDecoder().decode(User.self, from: data)
```

## Manual Conformance

To conform without the macro, use the keyed or unkeyed container APIs. This library's
`Decodable` is a separate protocol from the standard library's `Decodable`.

```swift
import FormaDecoder


struct User {
    let id: Int
    let name: String
}

extension User: Decodable {
    private enum CodingKeys: String, CodingKey {
        case id
        case name
    }
    
    init(
        from decoder: inout some Decoder & ~Escapable,
        context: inout Void
    ) throws(DecodingError) {
        self = try decoder.decode(keyedBy: CodingKeys.self) { container throws(DecodingError) in
            try container.decode(
                to: User.init,
                (
                    (.id, .decode(Int.self)),
                    (.name, .decode(String.self)),
                )
            )
        }
    }
}
```
