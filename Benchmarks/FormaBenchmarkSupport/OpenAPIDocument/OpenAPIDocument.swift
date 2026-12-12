public import protocol Swift::Decodable
public import protocol Swift::Decoder
public import protocol Swift::Encodable
package import Forma

/// A decoded OpenAPI 3.0 document.
///
/// See <https://spec.openapis.org/oas/v3.0.1.html>.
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
    @Codable
    package struct Info: Swift::Decodable, Swift::Encodable {
        package var title: String
        package var description: String?
        package var termsOfService: String?
        package var contact: OpenAPIDocument.Contact?
        package var license: OpenAPIDocument.License?
        package var version: String
    }

    @Codable
    package struct Contact: Swift::Decodable, Swift::Encodable {
        package var name: String?
        package var url: String?
        package var email: String?
    }

    @Codable
    package struct License: Swift::Decodable, Swift::Encodable {
        package var name: String
        package var url: String?
    }

    @Codable
    package struct Server: Swift::Decodable, Swift::Encodable {
        package var url: String
        package var description: String?
        package var variables: KeyValuePairs<String, OpenAPIDocument.ServerVariable>?
    }

    @Codable
    package struct ServerVariable: Swift::Decodable, Swift::Encodable {
        package var enumeration: [String]?
        package var defaultValue: String?
        package var description: String?

        private enum CodingKeys: String, CodingKey {
            case enumeration = "enum"
            case defaultValue = "default"
            case description
        }
    }

    @Codable
    package struct PathItem: Swift::Decodable, Swift::Encodable {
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

    @Codable
    package struct Parameter: Swift::Decodable, Swift::Encodable {
        package var name: String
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

    @Codable
    package struct RequestBody: Swift::Decodable, Swift::Encodable {
        package var description: String?
        package var content: KeyValuePairs<String, OpenAPIDocument.MediaType>
        package var required: Bool?
    }

    @Codable
    package struct MediaType: Swift::Decodable, Swift::Encodable {
        package var schema: OpenAPIDocument.Schema?
        package var example: String?
        package var examples: KeyValuePairs<String, OpenAPIDocument.Example>?
        package var encoding: KeyValuePairs<String, OpenAPIDocument.Encoding>?
    }

    @Codable
    package struct Encoding: Swift::Decodable, Swift::Encodable {
        package var contentType: String?
        package var headers: KeyValuePairs<String, OpenAPIDocument.Header>?
        package var style: String?
        package var explode: Bool?
        package var allowReserved: Bool?
    }

    @Codable
    package struct Response: Swift::Decodable, Swift::Encodable {
        package var description: String
        package var headers: KeyValuePairs<String, OpenAPIDocument.Header>?
        package var content: KeyValuePairs<String, OpenAPIDocument.MediaType>?
        package var links: KeyValuePairs<String, OpenAPIDocument.Link>?
    }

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

    @Codable
    package struct Example: Swift::Decodable, Swift::Encodable {
        package var summary: String?
        package var description: String?
        package var value: String?
        package var externalValue: String?
    }

    @Codable
    package struct Link: Swift::Decodable, Swift::Encodable {
        package var operationRef: String?
        package var operationId: String?
        package var parameters: [String: String]?
        package var description: String?
        package var server: OpenAPIDocument.Server?
    }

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
    package struct Schema: Swift::Decodable, Swift::Encodable {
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
        package var properties: KeyValuePairs<String, OpenAPIDocument.Schema>?
        package var allOf: [OpenAPIDocument.Schema]?
        package var oneOf: [OpenAPIDocument.Schema]?
        package var anyOf: [OpenAPIDocument.Schema]?
        package var discriminator: OpenAPIDocument.Discriminator?
        package var maximum: Double?
        package var minimum: Double?
        package var pattern: String?
        package var externalDocs: OpenAPIDocument.ExternalDocs?
        package var xml: OpenAPIDocument.XML?

        private var _items: Indirect<OpenAPIDocument.Schema>?
        private var _additionalProperties: Indirect<OpenAPIDocument.Schema>?
        private var _not: Indirect<OpenAPIDocument.Schema>?

        package var items: OpenAPIDocument.Schema? {
            _items?.value
        }

        package var additionalProperties: OpenAPIDocument.Schema? {
            _additionalProperties?.value
        }

        package var not: OpenAPIDocument.Schema? {
            _not?.value
        }

        // Encoding every property in one pack expansion makes the type
        // checker time out for this many recursively nested properties, so
        // they are encoded in smaller batches (the macro skips the generated
        // function when one is declared manually).
        package func encode(
            to encoder: inout some Forma::Encoder & ~Copyable & ~Escapable,
            with context: inout Void,
        ) throws(Forma::EncodingError) {
            _ = try encoder.container(keyedBy: CodingKeys.self) { container throws(Forma::EncodingError) in
                try container.encode(with: &context, (key: .ref, value: .encode(self.ref)))
                try container.encode(with: &context, (key: .title, value: .encode(self.title)))
                try container.encode(with: &context, (key: .description, value: .encode(self.description)))
                try container.encode(with: &context, (key: .type, value: .encode(self.type)))
                try container.encode(with: &context, (key: .format, value: .encode(self.format)))

                try container.encode(with: &context, (key: .enumeration, value: .encode(self.enumeration)))
                try container.encode(with: &context, (key: .nullable, value: .encode(self.nullable)))
                try container.encode(with: &context, (key: .deprecated, value: .encode(self.deprecated)))
                try container.encode(with: &context, (key: .readOnly, value: .encode(self.readOnly)))
                try container.encode(with: &context, (key: .writeOnly, value: .encode(self.writeOnly)))

                try container.encode(with: &context, (key: .required, value: .encode(self.required)))
                try container.encode(with: &context, (key: .properties, value: .encode(self.properties)))
                try container.encode(with: &context, (key: .allOf, value: .encode(self.allOf)))
                try container.encode(with: &context, (key: .oneOf, value: .encode(self.oneOf)))
                try container.encode(with: &context, (key: .anyOf, value: .encode(self.anyOf)))

                try container.encode(
                    with: &context,
                    (key: .discriminator, value: .encode(self.discriminator)),
                )
                try container.encode(with: &context, (key: .maximum, value: .encode(self.maximum)))
                try container.encode(with: &context, (key: .minimum, value: .encode(self.minimum)))
                try container.encode(with: &context, (key: .pattern, value: .encode(self.pattern)))
                try container.encode(
                    with: &context,
                    (key: .externalDocs, value: .encode(self.externalDocs)),
                )

                try container.encode(with: &context, (key: .xml, value: .encode(self.xml)))
                try container.encode(with: &context, (key: ._items, value: .encode(self._items)))
                try container.encode(
                    with: &context,
                    (key: ._additionalProperties, value: .encode(self._additionalProperties)),
                )
                try container.encode(with: &context, (key: ._not, value: .encode(self._not)))
            }
        }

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
            case _items = "items"
            case _additionalProperties = "additionalProperties"
            case allOf
            case oneOf
            case anyOf
            case _not = "not"
            case discriminator
            case maximum
            case minimum
            case pattern
            case externalDocs
            case xml
        }
    }

    @Codable
    package struct Discriminator: Swift::Decodable, Swift::Encodable {
        package var propertyName: String
        package var mapping: [String: String]?
    }

    @Codable
    package struct XML: Swift::Decodable, Swift::Encodable {
        package var name: String?
        package var namespace: String?
        package var prefix: String?
        package var attribute: Bool?
        package var wrapped: Bool?
    }

    @Codable
    package struct SecurityScheme: Swift::Decodable, Swift::Encodable {
        package var type: String
        package var description: String?
        package var name: String?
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

    @Codable
    package struct OAuthFlows: Swift::Decodable, Swift::Encodable {
        package var implicit: OpenAPIDocument.OAuthFlow?
        package var password: OpenAPIDocument.OAuthFlow?
        package var clientCredentials: OpenAPIDocument.OAuthFlow?
        package var authorizationCode: OpenAPIDocument.OAuthFlow?
    }

    @Codable
    package struct OAuthFlow: Swift::Decodable, Swift::Encodable {
        package var authorizationUrl: String?
        package var tokenUrl: String?
        package var refreshUrl: String?
        package var scopes: [String: String]?
    }

    @Codable
    package struct Tag: Swift::Decodable, Swift::Encodable {
        package var name: String
        package var description: String?
        package var externalDocs: OpenAPIDocument.ExternalDocs?
    }

    @Codable
    package struct ExternalDocs: Swift::Decodable, Swift::Encodable {
        package var description: String?
        package var url: String
    }
}
