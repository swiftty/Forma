/// The location of a value inside a serialized document, from the root.
///
/// Each component is a string key, an integer key or an array index. Errors
/// report the coding path of the value that failed.
public struct CodingPath: Sendable, Equatable {
    /// One step of a ``CodingPath``.
    public enum Component: Sendable, Hashable {
        case stringKey(String)
        case intKey(Int)
        case index(Int)
    }

    /// The components from the root, outermost first.
    public var components: [Component]

    public init(components: [Component] = []) {
        self.components = components
    }
}

extension CodingPath: ExpressibleByArrayLiteral {
    @inlinable
    public init(arrayLiteral elements: Component...) {
        self.init(components: elements)
    }
}

extension CodingPath {
    @inlinable
    public mutating func append(_ component: Component) {
        components.append(component)
    }

    @inlinable
    public mutating func removeLast() {
        components.removeLast()
    }
}

extension CodingPath {
    @inlinable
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
    @inlinable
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
package struct AnyCodingKey: CodingKey, Sendable, Hashable {
    @usableFromInline
    package var stringValue: String

    @usableFromInline
    package var intValue: Int?

    @inlinable
    package init(stringValue: String) {
        self.stringValue = stringValue
        self.intValue = Int(stringValue)
    }

    /// Creates a key with the string and integer representations already known.
    ///
    /// Unlike ``init(stringValue:)`` this never parses the string to discover
    /// an integer value, so it is cheap for the keys produced by
    /// ``CodingKeyRepresentable`` values.
    @inlinable
    package init(stringValue: String, intValue: Int?) {
        self.stringValue = stringValue
        self.intValue = intValue
    }

    @inlinable
    package init(intValue: Int) {
        self.stringValue = "\(intValue)"
        self.intValue = intValue
    }

    @inlinable
    package init(_ codingKey: any CodingKey) {
        if let intValue = codingKey.intValue {
            self.init(intValue: intValue)
        } else {
            // The string is already decoded; do not re-parse it for an integer.
            self.init(stringValue: codingKey.stringValue, intValue: nil)
        }
    }

    @inlinable
    package func convert<Key: CodingKey>(to type: Key.Type) -> Key? {
        intValue.flatMap(Key.init(intValue:)) ?? Key(stringValue: stringValue)
    }
}
