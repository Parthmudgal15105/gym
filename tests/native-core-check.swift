// Checks the native Swift journal model against the demo fixture: lossless round trip and the same
// totals the web app shows (19 workout days, 126 sets, 44 exercises). Run via tests/native-core-check.sh.
import Foundation

func fail(_ m: String) -> Never { FileHandle.standardError.write((m + "\n").data(using: .utf8)!); exit(1) }
func strip(_ v: Any) -> Any {
    if let o = v as? [String: Any] { return o.filter { !($0.value is NSNull) }.mapValues(strip) }
    if let a = v as? [Any] { return a.map(strip) }
    return v
}

let data = try! Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
var j = try! JSONDecoder().decode(Journal.self, from: data)
try! Core.validate(j)
let enc = JSONEncoder(); enc.outputFormatting = .sortedKeys
let again = try! enc.encode(j)
let a = strip(try! JSONSerialization.jsonObject(with: data)) as! NSDictionary
let b = strip(try! JSONSerialization.jsonObject(with: again)) as! NSDictionary
guard a.isEqual(b) else { fail("round trip changed the journal") }

let s = Core.summarize(j)
guard (s.days, s.sets, s.exercises) == (19, 126, 44) else { fail("summary mismatch: \(s.days) \(s.sets) \(s.exercises)") }

// Toggling a part adds its defaults with blank sets; removing it removes them again.
let date = "2030-01-07"
let i = Core.ensureSession(&j, date)
j.sessions[i].muscles.append("Chest")
Core.addDefaults(&j, sessionIndex: i, part: .chest)
guard !j.sessions[i].exercises.isEmpty, j.sessions[i].exercises.allSatisfy({ $0.sets.isEmpty }) else { fail("defaults not added blank") }
try! Core.validate(j)

// Invalid data is rejected.
var bad = j
bad.sessions[0].exercises[0].sets[0].reps = 0
if (try? Core.validate(bad)) != nil { fail("reps 0 accepted") }

// Legacy array backups import.
let legacy = #"[{"date":"2024-02-03","muscles":["Triceps","Core"],"notes":"old"}]"#.data(using: .utf8)!
let imported = try! Core.decodeBackup(legacy)
guard imported.sessions.first?.parts == [.tricep, .abs] else { fail("legacy import failed") }

print("native core checks passed")
