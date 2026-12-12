import Testing
@testable import FormaMacroPlugin

@Test
private func `snake case conversion`() {
    #expect("id".lowerSnakeCaseFromLowerCamelCase() == "id")
    #expect("userName".lowerSnakeCaseFromLowerCamelCase() == "user_name")
    #expect("oneTwoThree".lowerSnakeCaseFromLowerCamelCase() == "one_two_three")
    #expect("URLString".lowerSnakeCaseFromLowerCamelCase() == "_u_r_l_string")
    #expect("value2X".lowerSnakeCaseFromLowerCamelCase() == "value2_x")
    #expect("_privateValue_".lowerSnakeCaseFromLowerCamelCase() == "_private_value_")
    #expect("__".lowerSnakeCaseFromLowerCamelCase() == "__")
}

@Test
private func `coding key strategy uses property names as-is by default`() {
    #expect(CodingKeyStrategy.default.codingKey(for: "userName") == "userName")
    #expect(CodingKeyStrategy.default.codingKey(for: "`default`") == "default")
}

@Test
private func `coding key strategy converts property names to snake case`() {
    #expect(CodingKeyStrategy.snakecased.codingKey(for: "userName") == "user_name")
    #expect(CodingKeyStrategy.snakecased.codingKey(for: "`default`") == "default")
}
