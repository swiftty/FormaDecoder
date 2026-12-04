public struct CodingPath: Sendable, Equatable {
    public enum Component: Sendable, Hashable {
        case stringKey(String)
        case intKey(Int)
        case index(Int)
    }

    public var components: [Component]

    public init(components: [Component] = []) {
        self.components = components
    }
}

extension CodingPath {
    public mutating func append(_ component: Component) {
        components.append(component)
    }

    public mutating func removeLast() {
        components.removeLast()
    }
}

extension CodingPath {
    public func appending(_ component: Component) -> CodingPath {
        CodingPath(components: components + [component])
    }
}

extension CodingPath: CustomStringConvertible {
    public var description: String {
        let inner =
            components
            .map { comp in
                switch comp {
                case .stringKey(let value): return #""\#(value)""#
                case .intKey(let value): return "\(value)"
                case .index(let index): return "[\(index)]"
                }
            }
            .joined(separator: ".")
        return "CodingPath(\(inner))"
    }
}

extension CodingPath.Component {
    public init(key: some CodingKey) {
        if let intValue = key.intValue {
            self = .intKey(intValue)
        } else {
            self = .stringKey(key.stringValue)
        }
    }
}

// MARK: - type-erased CodingKey
@usableFromInline
struct AnyCodingKey: CodingKey, Sendable, Hashable {
    @usableFromInline
    var stringValue: String

    @usableFromInline
    var intValue: Int?

    @usableFromInline
    init(stringValue: String) {
        self.stringValue = stringValue
        self.intValue = Int(stringValue)
    }

    @usableFromInline
    init(intValue: Int) {
        self.stringValue = "\(intValue)"
        self.intValue = intValue
    }

    @usableFromInline
    init(_ codingKey: any CodingKey) {
        if let intValue = codingKey.intValue {
            self.init(intValue: intValue)
        } else {
            self.init(stringValue: codingKey.stringValue)
        }
    }

    func convert<Key: CodingKey>(to type: Key.Type) -> Key? {
        intValue.flatMap(Key.init(intValue:)) ?? Key(stringValue: stringValue)
    }
}
