public import protocol Swift::Decodable
public import protocol Swift::Decoder
public import protocol Swift::Encodable
public import Serialization
package import Forma

/// A decoded OpenAPI 3.0 document.
///
/// See <https://spec.openapis.org/oas/v3.0.1.html>.
@CommonSerializable
@CommonDeserializable
@Codable
package struct OpenAPIDocument: Swift::Decodable, Swift::Encodable {
    package var openapi: String
    package var info: OpenAPIDocument.Info
    package var servers: [OpenAPIDocument.Server]?
    package var paths: KeyValuePairs<String, OpenAPIDocument.PathItem>?
    package var components: OpenAPIDocument.Components?
    package var security: [KeyValuePairs<String, [String]>]?
    package var tags: [OpenAPIDocument.Tag]?
    package var externalDocs: OpenAPIDocument.ExternalDocs?
}

// The `@Codable` expansions of nested declarations are emitted at file
// scope, so stored property types are qualified with `OpenAPIDocument`.
extension OpenAPIDocument {
    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct Info: Swift::Decodable, Swift::Encodable {
        package var title: String
        package var description: String?
        package var termsOfService: String?
        package var contact: OpenAPIDocument.Contact?
        package var license: OpenAPIDocument.License?
        package var version: String
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct Contact: Swift::Decodable, Swift::Encodable {
        package var name: String?
        package var url: String?
        package var email: String?
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct License: Swift::Decodable, Swift::Encodable {
        package var name: String
        package var url: String?
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct Server: Swift::Decodable, Swift::Encodable {
        package var url: String
        package var description: String?
        package var variables: KeyValuePairs<String, OpenAPIDocument.ServerVariable>?
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct ServerVariable: Swift::Decodable, Swift::Encodable {
        @SerializedName("enum")
        package var enumeration: [String]?
        @SerializedName("default")
        package var defaultValue: String?
        package var description: String?

        private enum CodingKeys: String, CodingKey {
            case enumeration = "enum"
            case defaultValue = "default"
            case description
        }
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct PathItem: Swift::Decodable, Swift::Encodable {
        @SerializedName("$ref")
        package var ref: String?
        package var summary: String?
        package var description: String?
        package var get: OpenAPIDocument.Operation?
        package var put: OpenAPIDocument.Operation?
        package var post: OpenAPIDocument.Operation?
        package var delete: OpenAPIDocument.Operation?
        package var options: OpenAPIDocument.Operation?
        package var head: OpenAPIDocument.Operation?
        package var patch: OpenAPIDocument.Operation?
        package var trace: OpenAPIDocument.Operation?
        package var servers: [OpenAPIDocument.Server]?
        package var parameters: [OpenAPIDocument.Parameter]?

        private enum CodingKeys: String, CodingKey {
            case ref = "$ref"
            case summary
            case description
            case get
            case put
            case post
            case delete
            case options
            case head
            case patch
            case trace
            case servers
            case parameters
        }
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct Operation: Swift::Decodable, Swift::Encodable {
        package var tags: [String]?
        package var summary: String?
        package var description: String?
        package var externalDocs: OpenAPIDocument.ExternalDocs?
        package var operationId: String?
        package var parameters: [OpenAPIDocument.Parameter]?
        package var requestBody: OpenAPIDocument.RequestBody?
        package var responses: KeyValuePairs<String, OpenAPIDocument.Response>
        package var callbacks: KeyValuePairs<String, KeyValuePairs<String, OpenAPIDocument.PathItem>>?
        package var deprecated: Bool?
        package var security: [KeyValuePairs<String, [String]>]?
        package var servers: [OpenAPIDocument.Server]?
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct Parameter: Swift::Decodable, Swift::Encodable {
        package var name: String
        @SerializedName("in")
        package var location: String
        package var description: String?
        package var required: Bool?
        package var deprecated: Bool?
        package var allowEmptyValue: Bool?
        package var style: String?
        package var explode: Bool?
        package var allowReserved: Bool?
        package var schema: OpenAPIDocument.Schema?
        package var example: String?
        package var examples: KeyValuePairs<String, OpenAPIDocument.Example>?
        package var content: KeyValuePairs<String, OpenAPIDocument.MediaType>?

        private enum CodingKeys: String, CodingKey {
            case name
            case location = "in"
            case description
            case required
            case deprecated
            case allowEmptyValue
            case style
            case explode
            case allowReserved
            case schema
            case example
            case examples
            case content
        }
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct RequestBody: Swift::Decodable, Swift::Encodable {
        package var description: String?
        package var content: KeyValuePairs<String, OpenAPIDocument.MediaType>
        package var required: Bool?
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct MediaType: Swift::Decodable, Swift::Encodable {
        package var schema: OpenAPIDocument.Schema?
        package var example: String?
        package var examples: KeyValuePairs<String, OpenAPIDocument.Example>?
        package var encoding: KeyValuePairs<String, OpenAPIDocument.Encoding>?
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct Encoding: Swift::Decodable, Swift::Encodable {
        package var contentType: String?
        package var headers: KeyValuePairs<String, OpenAPIDocument.Header>?
        package var style: String?
        package var explode: Bool?
        package var allowReserved: Bool?
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct Response: Swift::Decodable, Swift::Encodable {
        package var description: String
        package var headers: KeyValuePairs<String, OpenAPIDocument.Header>?
        package var content: KeyValuePairs<String, OpenAPIDocument.MediaType>?
        package var links: KeyValuePairs<String, OpenAPIDocument.Link>?
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct Header: Swift::Decodable, Swift::Encodable {
        package var description: String?
        package var required: Bool?
        package var deprecated: Bool?
        package var allowEmptyValue: Bool?
        package var style: String?
        package var explode: Bool?
        package var allowReserved: Bool?
        package var schema: OpenAPIDocument.Schema?
        package var example: String?
        package var examples: KeyValuePairs<String, OpenAPIDocument.Example>?
        package var content: KeyValuePairs<String, OpenAPIDocument.MediaType>?
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct Example: Swift::Decodable, Swift::Encodable {
        package var summary: String?
        package var description: String?
        package var value: String?
        package var externalValue: String?
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct Link: Swift::Decodable, Swift::Encodable {
        package var operationRef: String?
        package var operationId: String?
        package var parameters: [String: String]?
        package var description: String?
        package var server: OpenAPIDocument.Server?
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct Components: Swift::Decodable, Swift::Encodable {
        package var schemas: KeyValuePairs<String, OpenAPIDocument.Schema>?
        package var responses: KeyValuePairs<String, OpenAPIDocument.Response>?
        package var parameters: KeyValuePairs<String, OpenAPIDocument.Parameter>?
        package var examples: KeyValuePairs<String, OpenAPIDocument.Example>?
        package var requestBodies: KeyValuePairs<String, OpenAPIDocument.RequestBody>?
        package var headers: KeyValuePairs<String, OpenAPIDocument.Header>?
        package var securitySchemes: KeyValuePairs<String, OpenAPIDocument.SecurityScheme>?
        package var links: KeyValuePairs<String, OpenAPIDocument.Link>?
        package var callbacks: KeyValuePairs<String, OpenAPIDocument.PathItem>?
    }

    /// A JSON Schema object embedded in an OpenAPI document.
    ///
    /// Every field is optional because `Schema Object` fields are optional and
    /// because a schema may consist solely of a `$ref`.
    @Codable
    package struct Schema {
        package var ref: String?
        package var title: String?
        package var description: String?
        package var type: String?
        package var format: String?
        package var enumeration: [String]?
        package var nullable: Bool?
        package var deprecated: Bool?
        package var readOnly: Bool?
        package var writeOnly: Bool?
        package var required: [String]?
        package var discriminator: OpenAPIDocument.Discriminator?
        package var maximum: Double?
        package var minimum: Double?
        package var pattern: String?
        package var externalDocs: OpenAPIDocument.ExternalDocs?
        package var xml: OpenAPIDocument.XML?

        // Recursive members are decoded through `Deferred`, which captures
        // their source range and resolves them from a worklist after the root
        // value is decoded. Decoding them eagerly would recurse once per
        // nesting level and overflow the stack of deeply nested documents.
        @Deferred package var properties: KeyValuePairs<String, OpenAPIDocument.Schema>?
        @Deferred package var allOf: [OpenAPIDocument.Schema]?
        @Deferred package var oneOf: [OpenAPIDocument.Schema]?
        @Deferred package var anyOf: [OpenAPIDocument.Schema]?
        @Deferred package var items: OpenAPIDocument.Schema?
        @Deferred package var additionalProperties: OpenAPIDocument.Schema?
        @Deferred package var not: OpenAPIDocument.Schema?

        private enum CodingKeys: String, CodingKey {
            case ref = "$ref"
            case title
            case description
            case type
            case format
            case enumeration = "enum"
            case nullable
            case deprecated
            case readOnly
            case writeOnly
            case required
            case properties
            case items
            case additionalProperties
            case allOf
            case oneOf
            case anyOf
            case not
            case discriminator
            case maximum
            case minimum
            case pattern
            case externalDocs
            case xml
        }
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct Discriminator: Swift::Decodable, Swift::Encodable {
        package var propertyName: String
        package var mapping: [String: String]?
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct XML: Swift::Decodable, Swift::Encodable {
        package var name: String?
        package var namespace: String?
        package var prefix: String?
        package var attribute: Bool?
        package var wrapped: Bool?
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct SecurityScheme: Swift::Decodable, Swift::Encodable {
        package var type: String
        package var description: String?
        package var name: String?
        @SerializedName("in")
        package var location: String?
        package var scheme: String?
        package var bearerFormat: String?
        package var flows: OpenAPIDocument.OAuthFlows?
        package var openIdConnectUrl: String?

        private enum CodingKeys: String, CodingKey {
            case type
            case description
            case name
            case location = "in"
            case scheme
            case bearerFormat
            case flows
            case openIdConnectUrl
        }
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct OAuthFlows: Swift::Decodable, Swift::Encodable {
        package var implicit: OpenAPIDocument.OAuthFlow?
        package var password: OpenAPIDocument.OAuthFlow?
        package var clientCredentials: OpenAPIDocument.OAuthFlow?
        package var authorizationCode: OpenAPIDocument.OAuthFlow?
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct OAuthFlow: Swift::Decodable, Swift::Encodable {
        package var authorizationUrl: String?
        package var tokenUrl: String?
        package var refreshUrl: String?
        package var scopes: [String: String]?
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct Tag: Swift::Decodable, Swift::Encodable {
        package var name: String
        package var description: String?
        package var externalDocs: OpenAPIDocument.ExternalDocs?
    }

    @CommonSerializable
    @CommonDeserializable
    @Codable
    package struct ExternalDocs: Swift::Decodable, Swift::Encodable {
        package var description: String?
        package var url: String
    }
}

// MARK: -
extension OpenAPIDocument.Schema: Swift::Decodable, Swift::Encodable {

    package init(from decoder: any Swift.Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.ref = try container.decodeIfPresent(String.self, forKey: .ref)
        self.title = try container.decodeIfPresent(String.self, forKey: .title)
        self.description = try container.decodeIfPresent(String.self, forKey: .description)
        self.type = try container.decodeIfPresent(String.self, forKey: .type)
        self.format = try container.decodeIfPresent(String.self, forKey: .format)
        self.enumeration = try container.decodeIfPresent([String].self, forKey: .enumeration)
        self.nullable = try container.decodeIfPresent(Bool.self, forKey: .nullable)
        self.deprecated = try container.decodeIfPresent(Bool.self, forKey: .deprecated)
        self.readOnly = try container.decodeIfPresent(Bool.self, forKey: .readOnly)
        self.writeOnly = try container.decodeIfPresent(Bool.self, forKey: .writeOnly)
        self.required = try container.decodeIfPresent([String].self, forKey: .required)
        self.properties = try container.decodeIfPresent(
            KeyValuePairs<String, OpenAPIDocument.Schema>.self,
            forKey: .properties,
        )
        self.items = try container.decodeIfPresent(OpenAPIDocument.Schema.self, forKey: .items)
        self.additionalProperties = try container.decodeIfPresent(
            OpenAPIDocument.Schema.self,
            forKey: .additionalProperties,
        )
        self.allOf = try container.decodeIfPresent([OpenAPIDocument.Schema].self, forKey: .allOf)
        self.oneOf = try container.decodeIfPresent([OpenAPIDocument.Schema].self, forKey: .oneOf)
        self.anyOf = try container.decodeIfPresent([OpenAPIDocument.Schema].self, forKey: .anyOf)
        self.not = try container.decodeIfPresent(OpenAPIDocument.Schema.self, forKey: .not)
        self.discriminator = try container.decodeIfPresent(
            OpenAPIDocument.Discriminator.self,
            forKey: .discriminator,
        )
        self.maximum = try container.decodeIfPresent(Double.self, forKey: .maximum)
        self.minimum = try container.decodeIfPresent(Double.self, forKey: .minimum)
        self.pattern = try container.decodeIfPresent(String.self, forKey: .pattern)
        self.externalDocs = try container.decodeIfPresent(
            OpenAPIDocument.ExternalDocs.self,
            forKey: .externalDocs,
        )
        self.xml = try container.decodeIfPresent(OpenAPIDocument.XML.self, forKey: .xml)
    }

    package func encode(to encoder: any Swift.Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(ref, forKey: .ref)
        try container.encodeIfPresent(title, forKey: .title)
        try container.encodeIfPresent(description, forKey: .description)
        try container.encodeIfPresent(type, forKey: .type)
        try container.encodeIfPresent(format, forKey: .format)
        try container.encodeIfPresent(enumeration, forKey: .enumeration)
        try container.encodeIfPresent(nullable, forKey: .nullable)
        try container.encodeIfPresent(deprecated, forKey: .deprecated)
        try container.encodeIfPresent(readOnly, forKey: .readOnly)
        try container.encodeIfPresent(writeOnly, forKey: .writeOnly)
        try container.encodeIfPresent(required, forKey: .required)
        try container.encodeIfPresent(properties, forKey: .properties)
        try container.encodeIfPresent(items, forKey: .items)
        try container.encodeIfPresent(additionalProperties, forKey: .additionalProperties)
        try container.encodeIfPresent(allOf, forKey: .allOf)
        try container.encodeIfPresent(oneOf, forKey: .oneOf)
        try container.encodeIfPresent(anyOf, forKey: .anyOf)
        try container.encodeIfPresent(not, forKey: .not)
        try container.encodeIfPresent(discriminator, forKey: .discriminator)
        try container.encodeIfPresent(maximum, forKey: .maximum)
        try container.encodeIfPresent(minimum, forKey: .minimum)
        try container.encodeIfPresent(pattern, forKey: .pattern)
        try container.encodeIfPresent(externalDocs, forKey: .externalDocs)
        try container.encodeIfPresent(xml, forKey: .xml)
    }
}

extension OpenAPIDocument.Schema: CommonSerializable, CommonDeserializable {
    enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
        case ref
        case title
        case description
        case type
        case format
        case enumeration
        case nullable
        case deprecated
        case readOnly
        case writeOnly
        case required
        case discriminator
        case maximum
        case minimum
        case pattern
        case externalDocs
        case xml
        case properties
        case allOf
        case oneOf
        case anyOf
        case items
        case additionalProperties
        case not
        case unknown

        @_transparent
        var staticString: StaticString {
            switch self {
            case .ref:
                "$ref"
            case .title:
                "title"
            case .description:
                "description"
            case .type:
                "type"
            case .format:
                "format"
            case .enumeration:
                "enum"
            case .nullable:
                "nullable"
            case .deprecated:
                "deprecated"
            case .readOnly:
                "readOnly"
            case .writeOnly:
                "writeOnly"
            case .required:
                "required"
            case .discriminator:
                "discriminator"
            case .maximum:
                "maximum"
            case .minimum:
                "minimum"
            case .pattern:
                "pattern"
            case .externalDocs:
                "externalDocs"
            case .xml:
                "xml"
            case .properties:
                "properties"
            case .allOf:
                "allOf"
            case .oneOf:
                "oneOf"
            case .anyOf:
                "anyOf"
            case .items:
                "items"
            case .additionalProperties:
                "additionalProperties"
            case .not:
                "not"
            case .unknown:
                fatalError()
            }
        }

        static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
            switch UTF8SpanComparator(key) {
            case "$ref":
                .ref
            case "title":
                .title
            case "description":
                .description
            case "type":
                .type
            case "format":
                .format
            case "enum":
                .enumeration
            case "nullable":
                .nullable
            case "deprecated":
                .deprecated
            case "readOnly":
                .readOnly
            case "writeOnly":
                .writeOnly
            case "required":
                .required
            case "discriminator":
                .discriminator
            case "maximum":
                .maximum
            case "minimum":
                .minimum
            case "pattern":
                .pattern
            case "externalDocs":
                .externalDocs
            case "xml":
                .xml
            case "properties":
                .properties
            case "allOf":
                .allOf
            case "oneOf":
                .oneOf
            case "anyOf":
                .anyOf
            case "items":
                .items
            case "additionalProperties":
                .additionalProperties
            case "not":
                .not
            default:
                .unknown
            }
        }
    }

    package static func deserialize(
        from deserializer: consuming some CommonDeserializer & ~Copyable & ~Escapable
    ) throws(DeserializationError) -> OpenAPIDocument.Schema {
        var structDeserializer = try deserializer.beginStruct()
        var ref: String?
        var title: String?
        var description: String?
        var type: String?
        var format: String?
        var enumeration: [String]?
        var nullable: Bool?
        var deprecated: Bool?
        var readOnly: Bool?
        var writeOnly: Bool?
        var required: [String]?
        var discriminator: OpenAPIDocument.Discriminator?
        var maximum: Double?
        var minimum: Double?
        var pattern: String?
        var externalDocs: OpenAPIDocument.ExternalDocs?
        var xml: OpenAPIDocument.XML?
        var properties: KeyValuePairs<String, OpenAPIDocument.Schema>?
        var allOf: [OpenAPIDocument.Schema]?
        var oneOf: [OpenAPIDocument.Schema]?
        var anyOf: [OpenAPIDocument.Schema]?
        var items: OpenAPIDocument.Schema?
        var additionalProperties: OpenAPIDocument.Schema?
        var not: OpenAPIDocument.Schema?
        while let _field = try structDeserializer.nextField(CommonFields.self) {
            switch _field {
            case .ref:
                ref = try structDeserializer.nextValue().deserialize(String?.self)
            case .title:
                title = try structDeserializer.nextValue().deserialize(String?.self)
            case .description:
                description = try structDeserializer.nextValue().deserialize(String?.self)
            case .type:
                type = try structDeserializer.nextValue().deserialize(String?.self)
            case .format:
                format = try structDeserializer.nextValue().deserialize(String?.self)
            case .enumeration:
                enumeration = try structDeserializer.nextValue().deserialize([String]?.self)
            case .nullable:
                nullable = try structDeserializer.nextValue().deserialize(Bool?.self)
            case .deprecated:
                deprecated = try structDeserializer.nextValue().deserialize(Bool?.self)
            case .readOnly:
                readOnly = try structDeserializer.nextValue().deserialize(Bool?.self)
            case .writeOnly:
                writeOnly = try structDeserializer.nextValue().deserialize(Bool?.self)
            case .required:
                required = try structDeserializer.nextValue().deserialize([String]?.self)
            case .discriminator:
                discriminator = try structDeserializer.nextValue().deserialize(OpenAPIDocument.Discriminator?.self)
            case .maximum:
                maximum = try structDeserializer.nextValue().deserialize(Double?.self)
            case .minimum:
                minimum = try structDeserializer.nextValue().deserialize(Double?.self)
            case .pattern:
                pattern = try structDeserializer.nextValue().deserialize(String?.self)
            case .externalDocs:
                externalDocs = try structDeserializer.nextValue().deserialize(OpenAPIDocument.ExternalDocs?.self)
            case .xml:
                xml = try structDeserializer.nextValue().deserialize(OpenAPIDocument.XML?.self)
            case .properties:
                properties = try structDeserializer.nextValue().deserialize(
                    KeyValuePairs<String, OpenAPIDocument.Schema>?.self)
            case .allOf:
                allOf = try structDeserializer.nextValue().deserialize([OpenAPIDocument.Schema]?.self)
            case .oneOf:
                oneOf = try structDeserializer.nextValue().deserialize([OpenAPIDocument.Schema]?.self)
            case .anyOf:
                anyOf = try structDeserializer.nextValue().deserialize([OpenAPIDocument.Schema]?.self)
            case .items:
                items = try structDeserializer.nextValue().deserialize(OpenAPIDocument.Schema?.self)
            case .additionalProperties:
                additionalProperties = try structDeserializer.nextValue().deserialize(OpenAPIDocument.Schema?.self)
            case .not:
                not = try structDeserializer.nextValue().deserialize(OpenAPIDocument.Schema?.self)
            case .unknown:
                try structDeserializer.nextValue().skip()
            }
        }
        try structDeserializer.finish()
        return OpenAPIDocument.Schema(
            ref: ref,
            title: title,
            description: description,
            type: type,
            format: format,
            enumeration: enumeration,
            nullable: nullable,
            deprecated: deprecated,
            readOnly: readOnly,
            writeOnly: writeOnly,
            required: required,
            discriminator: discriminator,
            maximum: maximum,
            minimum: minimum,
            pattern: pattern,
            externalDocs: externalDocs,
            xml: xml,
            properties: .init(properties),
            allOf: .init(allOf),
            oneOf: .init(oneOf),
            anyOf: .init(anyOf),
            items: .init(items),
            additionalProperties: .init(additionalProperties),
            not: .init(not),
        )
    }

    package func serialize(to serializer: consuming some CommonSerializer & ~Copyable & ~Escapable)
        throws(SerializationError)
    {
        try serializer.serializeStruct(fieldCount: 24) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: CommonFields.ref, value: self.ref)
            try structSerializer.serialize(field: CommonFields.title, value: self.title)
            try structSerializer.serialize(field: CommonFields.description, value: self.description)
            try structSerializer.serialize(field: CommonFields.type, value: self.type)
            try structSerializer.serialize(field: CommonFields.format, value: self.format)
            try structSerializer.serialize(field: CommonFields.enumeration, value: self.enumeration)
            try structSerializer.serialize(field: CommonFields.nullable, value: self.nullable)
            try structSerializer.serialize(field: CommonFields.deprecated, value: self.deprecated)
            try structSerializer.serialize(field: CommonFields.readOnly, value: self.readOnly)
            try structSerializer.serialize(field: CommonFields.writeOnly, value: self.writeOnly)
            try structSerializer.serialize(field: CommonFields.required, value: self.required)
            try structSerializer.serialize(field: CommonFields.discriminator, value: self.discriminator)
            try structSerializer.serialize(field: CommonFields.maximum, value: self.maximum)
            try structSerializer.serialize(field: CommonFields.minimum, value: self.minimum)
            try structSerializer.serialize(field: CommonFields.pattern, value: self.pattern)
            try structSerializer.serialize(field: CommonFields.externalDocs, value: self.externalDocs)
            try structSerializer.serialize(field: CommonFields.xml, value: self.xml)
            try structSerializer.serialize(field: CommonFields.properties, value: self.properties)
            try structSerializer.serialize(field: CommonFields.allOf, value: self.allOf)
            try structSerializer.serialize(field: CommonFields.oneOf, value: self.oneOf)
            try structSerializer.serialize(field: CommonFields.anyOf, value: self.anyOf)
            try structSerializer.serialize(field: CommonFields.items, value: self.items)
            try structSerializer.serialize(field: CommonFields.additionalProperties, value: self.additionalProperties)
            try structSerializer.serialize(field: CommonFields.not, value: self.not)
        }
    }
}
