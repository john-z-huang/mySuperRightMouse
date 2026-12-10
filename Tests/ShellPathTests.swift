import Foundation

@main
enum ShellPathTests {
    static func main() throws {
        let paths = [
            "/tmp/plain-name.txt",
            "/tmp/folder with spaces/file.txt",
            "/tmp/it's a folder/file's name.txt",
            "/tmp/$HOME; echo bad/`whoami` & file.txt",
            "/tmp/中文目录/文件名.txt",
            "/tmp/line\nbreak/file.txt",
        ]

        for path in paths {
            let url = URL(fileURLWithPath: path)
            let argument = ShellPath.argument(for: url)
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/bash")
            process.arguments = ["-c", "printf '%s' \(argument)"]
            let output = Pipe()
            process.standardOutput = output
            try process.run()
            let result = output.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            precondition(process.terminationStatus == 0)
            precondition(String(decoding: result, as: UTF8.self) == url.path, "Failed for \(path)")
        }

        precondition(ShellPath.argument(for: URL(fileURLWithPath: paths[0])) == paths[0])
        precondition(ShellPath.argument(for: URL(fileURLWithPath: paths[1])).hasPrefix("'"))
        print("ShellPathTests passed: \(paths.count) paths")
    }
}
