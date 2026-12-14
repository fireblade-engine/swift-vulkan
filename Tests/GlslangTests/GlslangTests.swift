import Glslang
import Testing

@Suite("Glslang C-API Dependency Tests")
struct GlslangTests {
    @Test("Process Initialization and Finalization")
    func testProcessLifecycle() {
        let result = glslang_initialize_process()
        #expect(result != 0)
        
        let resource = glslang_default_resource()
        #expect(resource != nil)
        if let resource {
            #expect(resource.pointee.max_lights == 32)
            #expect(resource.pointee.max_vertex_attribs == 64)
        }
        
        glslang_finalize_process()
    }

    @Test("Shader Compilation to SPIR-V")
    func testShaderCompilation() {
        #expect(glslang_initialize_process() != 0)
        defer { glslang_finalize_process() }

        let shaderSource = """
        #version 450
        layout(location = 0) in vec3 inPosition;
        void main() {
            gl_Position = vec4(inPosition, 1.0);
        }
        """

        let messages = glslang_messages_t(GLSLANG_MSG_SPV_RULES_BIT.rawValue | GLSLANG_MSG_VULKAN_RULES_BIT.rawValue)

        shaderSource.withCString { cStr in
            var input = glslang_input_t()
            input.language = GLSLANG_SOURCE_GLSL
            input.stage = GLSLANG_STAGE_VERTEX
            input.client = GLSLANG_CLIENT_VULKAN
            input.client_version = GLSLANG_TARGET_VULKAN_1_3
            input.target_language = GLSLANG_TARGET_SPV
            input.target_language_version = GLSLANG_TARGET_SPV_1_6
            input.code = cStr
            input.default_version = 450
            input.default_profile = GLSLANG_CORE_PROFILE
            input.force_default_version_and_profile = 0
            input.forward_compatible = 0
            input.messages = messages
            input.resource = glslang_default_resource()

            let shader = glslang_shader_create(&input)
            #expect(shader != nil)
            defer { glslang_shader_delete(shader) }

            let preprocessResult = glslang_shader_preprocess(shader, &input)
            #expect(preprocessResult != 0)

            let parseResult = glslang_shader_parse(shader, &input)
            if parseResult == 0 {
                if let infoLog = glslang_shader_get_info_log(shader) {
                    print("Shader parse error: \(String(cString: infoLog))")
                }
            }
            #expect(parseResult != 0)

            let program = glslang_program_create()
            #expect(program != nil)
            defer { glslang_program_delete(program) }

            glslang_program_add_shader(program, shader)

            let linkResult = glslang_program_link(program, Int32(messages.rawValue))
            if linkResult == 0 {
                if let infoLog = glslang_program_get_info_log(program) {
                    print("Program link error: \(String(cString: infoLog))")
                }
            }
            #expect(linkResult != 0)

            glslang_program_SPIRV_generate(program, GLSLANG_STAGE_VERTEX)

            let size = glslang_program_SPIRV_get_size(program)
            #expect(size > 0)

            let ptr = glslang_program_SPIRV_get_ptr(program)
            #expect(ptr != nil)
            if let ptr {
                #expect(ptr.pointee == 0x07230203) // SPIR-V Magic Number
            }
        }
    }
}
