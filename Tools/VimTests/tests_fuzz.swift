// ---- random commands: undo must always lead back to the original note ----
// FUZZ_RUNS / FUZZ_SEED in the environment run more or other sequences; a failure prints its seed.
struct SeededGenerator: RandomNumberGenerator {
  var state: UInt64
  mutating func next() -> UInt64 {   // SplitMix64
    state &+= 0x9E3779B97F4A7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
    z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
    return z ^ (z >> 31)
  }
}

let fuzzNotes = [
  "",
  "one",
  "# Lorem ipsum\n\nLorem ipsum (dolor \"sit\") amet, consectetur.\n\n\tindented {line}\n    four spaces\nUt enim ad minim.\n\nLast line",
  "| Left | Right |\n| :--- | ---: |\n| one | $a^2$ |\n| two | 2 |\n\n$$\nx = \\frac{1}{2}\n$$\n\nNội dung tiếng Việt 👍🏽 é\u{0301}\n\n",
  "\n\n\na\n\n",
  "image \u{FFFC} here\n\u{FFFC}\nend\n",
  "windows\r\nfile (a b)\r\n\r\n  last\r\nline",
  "mixed\u{2028}soft break\u{2029}para\u{85}nel\rcr\nlf\r\n",
]

/// The images of the note, in order: losing the attribute would lose the image
func imageNames() -> [Int] {
  var names = [Int]()
  tv.textStorage!.enumerateAttribute(NSAttributedString.Key("image"), in: NSRange(location: 0, length: tv.textStorage!.length)) { value, range, _ in
    if let value = value as? Int { names.append(contentsOf: Array(repeating: value, count: range.length)) }
  }
  return names
}

var fuzzing = ""   // the sequence being run, for crashes
NSSetUncaughtExceptionHandler { exception in
  print("FAIL crash: \(exception.reason ?? "")\n     \(fuzzing)"); fflush(stdout)
}

func fuzz(seed: UInt64, commands: Int) -> String? {
  var random = SeededGenerator(state: seed)
  func pick(_ options: [String]) -> String { options.randomElement(using: &random)! }
  func count() -> String { Int.random(in: 0..<4, using: &random) == 0 ? String(Int.random(in: 2...4, using: &random)) : "" }
  let motions = ["h", "j", "k", "l", "w", "b", "e", "W", "B", "E", "0", "^", "$", "gg", "G", "{", "}", "fe", "Fe", "t ", ";", ",", "n", "N", "*", "#", "gj", "gk", "+", "-"]
  let objects = ["iw", "aw", "iW", "i\"", "a\"", "i(", "a(", "i{", "ip", "ap"]
  let inserted = ["x", "new text", "a\nb", "đồng 👍🏽", "\n", "", "| a |", "$$"]

  let original = fuzzNotes.randomElement(using: &random)!
  load(original, 0)
  var image = 0
  for i in 0..<tv.textStorage!.length where (original as NSString).character(at: i) == 0xFFFC {
    tv.textStorage!.addAttribute(NSAttributedString.Key("image"), value: image, range: NSRange(location: i, length: 1))
    image += 1
  }
  let originalImages = imageNames()
  tv.setSelectedRange(NSRange(location: Int.random(in: 0...(original as NSString).length, using: &random), length: 0))

  var log = [String]()
  func failure(_ what: String) -> String { "seed \(seed): \(what)\n     note \(original.debugDescription)\n     after \(log.suffix(12))" }

  for _ in 0..<commands {
    let before = tv.string
    var readOnly = false
    var command = ""
    switch Int.random(in: 0..<17, using: &random) {
    case 0, 1: command = count() + pick(motions); readOnly = true
    case 2: command = count() + pick(["d", ">", "<"]) + count() + pick(motions + objects)
    case 3: command = "y" + pick(motions + objects + ["y"]); readOnly = true
    case 4: command = count() + pick(["dd", ">>", "<<", "x", "X", "D", "J", "gJ", "~", "rz", "Y"])
    case 5: command = "c" + pick(motions + objects + ["c"]) + "<text>"
    case 6, 7: command = pick(["i", "a", "I", "A", "o", "O", "s", "S", "C"]) + "<text>"
    case 8: command = count() + pick(["p", "P"])
    case 9: command = count() + "."
    case 10: command = count() + pick(["u", "<C-r>", "g-", "g+"])
    case 11, 12:
      command = pick(["v", "V"]) + count() + pick(motions) + pick(["", "o", "iw", "j"]) + pick(["d", "y", "c<text>", "x", "J", "p", "~", "u", "U", "rq", ">", "<", "<esc>", "Y", "D", "C<text>", "gv<esc>"])
    case 13: command = "<mouse>" + pick(["d", "y", "c<text>", "p", "U", "<esc>", "D", "."])
    case 14: command = pick(["<menu undo>", "<menu redo>"])
    case 15: command = "<copy elsewhere>"; readOnly = true
    default: command = "gv" + pick(["d", "y", "<esc>", "p"])
    }
    log.append(command)
    fuzzing = "seed \(seed), cursor \(tv.selectedRange()), text \(before.debugDescription), after \(log.suffix(6))"

    // Run it piece by piece: <…> are not keys
    var rest = Substring(command)
    while !rest.isEmpty {
      if rest.hasPrefix("<mouse>") {
        rest = rest.dropFirst(7)
        let a = Int.random(in: 0...tv.textStorage!.length, using: &random), b = Int.random(in: 0...tv.textStorage!.length, using: &random)
        // The mouse never splits a character
        let range = (tv.string as NSString).length == 0 || a == b ? NSRange(location: a, length: 0)
          : (tv.string as NSString).rangeOfComposedCharacterSequences(for: NSRange(location: min(a, b), length: abs(a - b)))
        tv.setSelectedRange(range); engine.mouseDidSelect(at: a < b ? NSMaxRange(range) : range.location, clicks: 1)
      } else if rest.hasPrefix("<text>") {
        rest = rest.dropFirst(6)
        guard engine.mode == .insert else { break }   // the command did not apply (empty line, no match)
        for _ in 0..<Int.random(in: 1...3, using: &random) {
          keys(pick(inserted).replacingOccurrences(of: "\n", with: "<cr>"))
          if Int.random(in: 0..<8, using: &random) == 0 { _ = menuKey("z"); if tv.undoMgr.canUndo { tv.undoMgr.undo() } }
        }
        keys("<esc>")
      } else if rest.hasPrefix("<menu undo>") {
        rest = ""; _ = menuKey("z"); if tv.undoMgr.canUndo { tv.undoMgr.undo() }
      } else if rest.hasPrefix("<menu redo>") {
        rest = ""; _ = menuKey("z", shift: true); if tv.undoMgr.canRedo { tv.undoMgr.redo() }
      } else if rest.hasPrefix("<copy elsewhere>") {
        rest = ""; testPasteboard.clearContents(); testPasteboard.setString(["word", "line\n", "a\nb"].randomElement(using: &random)!, forType: .string)
      } else if rest.first == "<", let close = rest.firstIndex(of: ">"), rest.distance(from: rest.startIndex, to: close) > 1 {
        keys(String(rest[...close])); rest = rest[rest.index(after: close)...]
      } else {
        keys(String(rest.removeFirst()))
      }
    }
    if engine.mode == .insert { keys("<esc>") }
    keys("<esc>")

    if readOnly, tv.string != before { return failure("\(command) changed the text") }
    if engine.mode != .normal { return failure("\(command) left \(engine.mode) mode") }
    if NSMaxRange(tv.selectedRange()) > tv.textStorage!.length { return failure("selection out of bounds") }
    if tv.undoMgr.groupingLevel > 0 { return failure("\(command) left an undo group open") }
  }

  let final = tv.string, finalImages = imageNames(), isLatest = !tv.undoMgr.canRedo
  var steps = 0
  while tv.undoMgr.canUndo, steps < 5000 { keys("u"); steps += 1 }
  if tv.string != original { return failure("undoing everything gives \(tv.string.debugDescription)") }
  if imageNames() != originalImages { return failure("undoing everything gives images \(imageNames())") }
  while tv.undoMgr.canRedo, steps < 10000 { keys("<C-r>"); steps += 1 }
  if isLatest, tv.string != final {
    return failure("redoing everything gives \(tv.string.debugDescription) instead of \(final.debugDescription)")
  }
  if isLatest, imageNames() != finalImages { return failure("redoing everything gives images \(imageNames()) instead of \(finalImages)") }
  return nil
}

do {
  let environment = ProcessInfo.processInfo.environment
  let runs = Int(environment["FUZZ_RUNS"] ?? "") ?? 400
  let first = UInt64(environment["FUZZ_SEED"] ?? "") ?? 1
  var failures = [String]()
  for seed in first..<(first + UInt64(runs)) {
    if let failure = fuzz(seed: seed, commands: 25) { failures.append(failure) }
    if failures.count >= 5 { break }
  }
  expect("\(runs) random sequences: undo leads back to the original", failures.isEmpty, "\n   " + failures.joined(separator: "\n   "))
}
