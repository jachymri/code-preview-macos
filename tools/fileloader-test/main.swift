// Tests FileLoader (Foundation only, runs on macOS or Linux):
//   swiftc -o /tmp/fl Shared/Sources/FileLoader.swift tools/fileloader-test/main.swift && mkdir -p /tmp/fl-out && /tmp/fl /tmp/fl-out
import Foundation
func check(_ c: Bool, _ m: String) { if !c { print("FAIL", m); exit(1) } }
let dir = URL(fileURLWithPath: CommandLine.arguments[1])
func write(_ name: String, _ data: Data) -> URL { let u = dir.appendingPathComponent(name); try! data.write(to: u); return u }
check(try! FileLoader.load(write("a.swift", Data("let x = 1\n".utf8))).text == "let x = 1\n", "utf8")
check(try! FileLoader.load(write("bom.txt", Data([0xEF,0xBB,0xBF]) + Data("hi".utf8))).text == "hi", "utf8 bom stripped")
check(try! FileLoader.load(write("u16.strings", Data([0xFF,0xFE, 0x68,0, 0x69,0]))).text == "hi", "utf16 le")
check(try! FileLoader.load(write("latin.txt", Data([0x63,0x61,0x66,0xE9]))).text == "café", "latin1 fallback")
check(try! FileLoader.load(write("empty", Data())).text == "", "empty")
do { _ = try FileLoader.load(write("bin", Data([0x7F,0x45,0x4C,0x46,0,0,1]))); check(false, "binary") } catch FileLoader.Error.binary {}
// Truncation inside a multi-byte char: 2 MB of 'a' then 'é' split across the cut.
var big = Data(repeating: 0x61, count: FileLoader.maxBytes - 1); big.append(contentsOf: [0xC3, 0xA9, 0x61])
let f = try! FileLoader.load(write("big.txt", big))
check(f.truncated && f.text.count == FileLoader.maxBytes - 1 && f.byteCount == big.count, "truncate at char boundary")
let bplist = try! PropertyListSerialization.data(fromPropertyList: ["Name": "Code Preview", "Count": 3], format: .binary, options: 0)
let pl = try! FileLoader.load(write("Info.plist", bplist)).text
check(pl.contains("<key>Name</key>") && pl.contains("<string>Code Preview</string>"), "binary plist shown as XML")
print("FileLoader: all tests passed")
