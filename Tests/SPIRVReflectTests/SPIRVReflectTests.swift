import SPIRVReflect
import Testing

@Test func testSPIRVReflectModuleInit() {
    var module = SpvReflectShaderModule()
    let result = spvReflectCreateShaderModule(0, nil, &module)
    #expect(result == SPV_REFLECT_RESULT_ERROR_SPIRV_INVALID_CODE_SIZE)
}
