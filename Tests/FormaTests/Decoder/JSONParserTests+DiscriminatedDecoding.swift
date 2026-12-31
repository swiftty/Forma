#if SupportJSON
    import Foundation
    import Testing
    import FormaCore
    @testable import FormaJSON

    private struct Meta: Decodable, Equatable {
        var tag: String
        var count: Int

        init(tag: String, count: Int) {
            self.tag = tag
            self.count = count
        }

        private enum CodingKeys: String, CodingKey {
            case tag
            case count
        }

        init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
            self = try decoder.container(keyedBy: CodingKeys.self) { container throws(DecodingError) -> Meta in
                try container.decode(
                    to: { (tag: String, count: Int) in Meta(tag: tag, count: count) },
                    (
                        (.tag, .decode(String.self)),
                        (.count, .decode(Int.self)),
                    ),
                )
            }
        }
    }

    /// Conforms through `RawRepresentable where Self: Decodable`.
    private enum ShapeType: String, Decodable {
        case circle
        case rectangle
        case user
        case item
    }

    private enum Shape: Decodable, Equatable {
        case circle(radius: Double)
        case rectangle(width: Double, height: Double)
        case user(name: String, nickname: String?)
        case item(meta: Meta, value: Int)

        private enum CodingKeys: String, CodingKey {
            case type
            case radius
            case width
            case height
            case name
            case nickname
            case meta
            case value
        }

        init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
            self = try decoder.container(keyedBy: CodingKeys.self) { container throws(DecodingError) -> Shape in
                try container.decode(String.self, forKey: .type) {
                    type, payload throws(DecodingError) -> Shape in
                    switch type {
                    case "circle":
                        return .circle(radius: try payload.decode(Double.self, forKey: .radius))

                    case "rectangle":
                        let (width, height) = try payload.decode(
                            to: { (width: Double, height: Double) in (width, height) },
                            (
                                (.width, .decode(Double.self)),
                                (.height, .decode(Double.self)),
                            ),
                        )
                        return .rectangle(width: width, height: height)

                    case "user":
                        let (name, nickname) = try payload.decode(
                            to: { (name: String, nickname: String?) in (name, nickname) },
                            (
                                (.name, .decode(String.self)),
                                (.nickname, .decode(Optional<String>.self)),
                            ),
                        )
                        return .user(name: name, nickname: nickname)

                    case "item":
                        let (meta, value) = try payload.decode(
                            to: { (meta: Meta, value: Int) in (meta, value) },
                            (
                                (.meta, .decode(Meta.self)),
                                (.value, .decode(Int.self)),
                            ),
                        )
                        return .item(meta: meta, value: value)

                    default:
                        throw .dataCorrupted(
                            .init(
                                codingPath: payload.codingPath.appending(.stringKey(CodingKeys.type.stringValue)),
                                debugDescription: "Unknown shape type \(type)",
                            )
                        )
                    }
                }
            }
        }
    }

    private enum EnumShape: Decodable, Equatable {
        case circle(radius: Double)
        case rectangle(width: Double, height: Double)
        case user(name: String, nickname: String?)
        case item(meta: Meta, value: Int)

        private enum CodingKeys: String, CodingKey {
            case type
            case radius
            case width
            case height
            case name
            case nickname
            case meta
            case value
        }

        init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
            self = try decoder.container(keyedBy: CodingKeys.self) {
                container throws(DecodingError) -> EnumShape in
                try container.decode(ShapeType.self, forKey: .type) {
                    type, payload throws(DecodingError) -> EnumShape in
                    switch type {
                    case .circle:
                        return .circle(radius: try payload.decode(Double.self, forKey: .radius))

                    case .rectangle:
                        let (width, height) = try payload.decode(
                            to: { (width: Double, height: Double) in (width, height) },
                            (
                                (.width, .decode(Double.self)),
                                (.height, .decode(Double.self)),
                            ),
                        )
                        return .rectangle(width: width, height: height)

                    case .user:
                        let (name, nickname) = try payload.decode(
                            to: { (name: String, nickname: String?) in (name, nickname) },
                            (
                                (.name, .decode(String.self)),
                                (.nickname, .decode(Optional<String>.self)),
                            ),
                        )
                        return .user(name: name, nickname: nickname)

                    case .item:
                        let (meta, value) = try payload.decode(
                            to: { (meta: Meta, value: Int) in (meta, value) },
                            (
                                (.meta, .decode(Meta.self)),
                                (.value, .decode(Int.self)),
                            ),
                        )
                        return .item(meta: meta, value: value)
                    }
                }
            }
        }
    }

    private enum SnakeShape: Decodable, Equatable {
        case circle(radius: Double)

        private enum CodingKeys: String, CodingKey {
            case shapeType
            case radius
        }

        init(from decoder: inout some Decoder & ~Escapable, context: inout Void) throws(DecodingError) {
            self = try decoder.container(keyedBy: CodingKeys.self) {
                container throws(DecodingError) -> SnakeShape in
                try container.decode(String.self, forKey: .shapeType) {
                    type, payload throws(DecodingError) -> SnakeShape in
                    guard type == "circle" else {
                        throw .dataCorrupted(
                            .init(
                                codingPath: .init(components: [.stringKey(CodingKeys.shapeType.stringValue)]),
                                debugDescription: "Unknown shape type \(type)",
                            )
                        )
                    }
                    return .circle(radius: try payload.decode(Double.self, forKey: .radius))
                }
            }
        }
    }

    private func data(_ json: String) -> Data {
        Data(json.utf8)
    }

    private func expectDataCorrupted(
        sourceLocation: SourceLocation = #_sourceLocation,
        _ decode: () throws -> Void,
    ) {
        do {
            try decode()
            Issue.record("Expected a data corruption error", sourceLocation: sourceLocation)
        } catch let error as DecodingError {
            guard case .dataCorrupted = error else {
                Issue.record(
                    "Expected a data corruption error, received \(error)",
                    sourceLocation: sourceLocation,
                )
                return
            }
        } catch {
            Issue.record(
                "Expected a data corruption error, received \(error)",
                sourceLocation: sourceLocation,
            )
        }
    }

    // MARK: - Cases

    @Test
    private func `discriminated decoding decodes each case`() throws {
        #expect(
            try JSONDecoder().decode(Shape.self, from: data(#"{"type": "circle", "radius": 2.5}"#))
                == .circle(radius: 2.5)
        )
        #expect(
            try JSONDecoder().decode(
                Shape.self,
                from: data(#"{"type": "rectangle", "width": 3, "height": 4}"#),
            ) == .rectangle(width: 3, height: 4)
        )
        #expect(
            try JSONDecoder().decode(
                Shape.self,
                from: data(#"{"type": "user", "name": "swift", "nickname": "lang"}"#),
            ) == .user(name: "swift", nickname: "lang")
        )
    }

    @Test
    private func `enum discriminator switches on the raw representable case`() throws {
        #expect(
            try JSONDecoder().decode(EnumShape.self, from: data(#"{"type": "circle", "radius": 2.5}"#))
                == .circle(radius: 2.5)
        )
        #expect(
            try JSONDecoder().decode(
                EnumShape.self,
                from: data(#"{"height": 4, "type": "rectangle", "width": 3}"#),
            ) == .rectangle(width: 3, height: 4)
        )
    }

    @Test
    private func `raw representable discriminator decodes the enum case`() throws {
        #expect(try JSONDecoder().decode(ShapeType.self, from: data(#""circle""#)) == .circle)
        #expect(try JSONDecoder().decode(ShapeType.self, from: data(#""item""#)) == .item)
    }

    @Test
    private func `unknown raw discriminator value throws`() {
        expectDataCorrupted {
            _ = try JSONDecoder().decode(ShapeType.self, from: data(#""triangle""#))
        }
    }

    @Test
    private func `payload fields may precede the discriminator`() throws {
        #expect(
            try JSONDecoder().decode(Shape.self, from: data(#"{"radius": 2.5, "type": "circle"}"#))
                == .circle(radius: 2.5)
        )
        #expect(
            try JSONDecoder().decode(
                Shape.self,
                from: data(#"{"height": 4, "width": 3, "type": "rectangle"}"#),
            ) == .rectangle(width: 3, height: 4)
        )
    }

    @Test
    private func `nested payload before the discriminator is replayed`() throws {
        #expect(
            try JSONDecoder().decode(
                Shape.self,
                from: data(#"{"meta": {"tag": "x", "count": 2}, "type": "item", "value": 3}"#),
            ) == .item(meta: Meta(tag: "x", count: 2), value: 3)
        )
    }

    @Test
    private func `unknown keys are skipped`() throws {
        #expect(
            try JSONDecoder().decode(
                Shape.self,
                from: data(#"{"extra": {"nested": [1, 2]}, "type": "circle", "radius": 1, "other": null}"#),
            ) == .circle(radius: 1)
        )
    }

    @Test
    private func `duplicate payload keys keep the last value`() throws {
        #expect(
            try JSONDecoder().decode(
                Shape.self,
                from: data(#"{"type": "circle", "radius": 1, "radius": 2}"#),
            ) == .circle(radius: 2)
        )
    }

    @Test
    private func `missing optional payload field decodes as nil`() throws {
        #expect(
            try JSONDecoder().decode(Shape.self, from: data(#"{"type": "user", "name": "swift"}"#))
                == .user(name: "swift", nickname: nil)
        )
        #expect(
            try JSONDecoder().decode(
                Shape.self,
                from: data(#"{"type": "user", "name": "swift", "nickname": null}"#),
            ) == .user(name: "swift", nickname: nil)
        )
    }

    @Test
    private func `discriminator is applied at every nesting level`() throws {
        let shapes = try JSONDecoder().decode(
            [Shape].self,
            from: data(
                #"""
                [
                    {"type": "circle", "radius": 1},
                    {"width": 2, "type": "rectangle", "height": 3},
                    {"type": "user", "name": "swift"}
                ]
                """#
            ),
        )
        #expect(
            shapes == [
                .circle(radius: 1),
                .rectangle(width: 2, height: 3),
                .user(name: "swift", nickname: nil),
            ]
        )
    }

    @Test
    private func `key decoding strategy applies to the discriminator`() throws {
        let options = JSONDecoder.Options(keyDecodingStrategy: .convertFromSnakeCase)
        #expect(
            try JSONDecoder(options: options).decode(
                SnakeShape.self,
                from: data(#"{"shape_type": "circle", "radius": 1.5}"#),
            ) == .circle(radius: 1.5)
        )
    }

    // MARK: - Errors

    @Test
    private func `missing discriminator throws`() {
        expectDataCorrupted {
            _ = try JSONDecoder().decode(Shape.self, from: data(#"{"radius": 1}"#))
        }
    }

    @Test
    private func `missing payload field throws`() {
        expectDataCorrupted {
            _ = try JSONDecoder().decode(Shape.self, from: data(#"{"type": "circle"}"#))
        }
    }

    @Test
    private func `unknown discriminator throws`() {
        expectDataCorrupted {
            _ = try JSONDecoder().decode(Shape.self, from: data(#"{"type": "triangle", "radius": 1}"#))
        }
    }
#endif
