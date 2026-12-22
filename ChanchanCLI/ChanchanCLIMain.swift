import Foundation

@main
struct ChanchanCLIMain {
    static func main() async {
        let args = Array(CommandLine.arguments.dropFirst())
        guard let command = args.first else {
            printUsage()
            return
        }

        switch command {
        case "mcp":
            let server = ChanchanMCPServer()
            await server.runStdioLoop()

        case "tools":
            let tools = ChanchanMCPServer.toolDefinitions()
            printJSON(["tools": tools])

        case "devices":
            let engine = ChanchanToolEngine()
            do {
                let res = try await engine.execute(tool: "devices_list", arguments: [:])
                printJSON(res)
            } catch {
                fail(error.localizedDescription)
            }

        case "call":
            guard args.count >= 2 else {
                fail("Uso: chanchan-cli call <tool_name> ['{\"key\":\"value\"}']")
            }
            let toolName = args[1]
            let jsonArgsStr = args.count >= 3 ? args[2] : "{}"
            guard let data = jsonArgsStr.data(using: .utf8),
                  let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            else {
                fail("Argumentos JSON inválidos: \(jsonArgsStr)")
            }

            let engine = ChanchanToolEngine()
            do {
                let res = try await engine.execute(tool: toolName, arguments: parsed)
                printJSON(res)
            } catch {
                fail(error.localizedDescription)
            }

        case "--help", "-h", "help":
            printUsage()

        default:
            fail("Comando desconocido '\(command)'. Usa 'chanchan-cli --help'.")
        }
    }

    private static func printUsage() {
        let text = """
        chanchan-cli — CLI y Servidor MCP nativo de Chanchan (Swift + RealityKit + Metal)

        USO:
          chanchan-cli mcp                       Inicia el servidor MCP (JSON-RPC 2.0 sobre stdio)
          chanchan-cli tools                     Lista las 14 herramientas MCP con sus esquemas JSON
          chanchan-cli devices                   Lista dispositivos conectados (iPhone USB / Simulator / Android ADB)
          chanchan-cli call <tool> '<json>'      Ejecuta directamente cualquier herramienta MCP desde terminal

        EJEMPLOS:
          chanchan-cli call project_create '{"projectPath":"~/Desktop/MiApp.chan","prefix":"MiApp"}'
          chanchan-cli call project_inspect '{"projectPath":"~/Desktop/MiApp.chan"}'
          chanchan-cli call mockup3d_render '{"outputPath":"/tmp/hero.jpg","deviceId":"iphone-16-pro","yaw":-25,"pitch":8,"roll":5,"format":"jpeg"}'
          chanchan-cli call store_export_batch '{"projectPath":"~/Desktop/MiApp.chan","outputDir":"/tmp/export","presets":["appStore69","googlePlayPhone"],"languages":["es","en"],"prefix":"MiApp"}'
        """
        print(text)
    }

    private static func printJSON(_ object: [String: Any]) {
        if let data = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]),
           let str = String(data: data, encoding: .utf8) {
            print(str)
        }
    }

    private static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data("Error: \(message)\n".utf8))
        exit(1)
    }
}
