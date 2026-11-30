#!/usr/bin/env python3
# After merging a 0.2 lane: Stubs.swift keeps only the pieces no lane has written yet.
import re, pathlib
root = pathlib.Path(__file__).resolve().parent.parent / "App/Sources"
stubs = [
 (r"\bstruct\s+GoThroughView\b", 'struct GoThroughView: View { var body: some View { Text("Go through").frame(maxWidth: .infinity, maxHeight: .infinity) } }'),
 (r"\bfunc\s+toggleGoThrough\b", 'extension AppModel { func toggleGoThrough() { goingThrough.toggle() } }'),
 (r"\bfunc\s+applyBlocks\b", 'extension AppModel {\n    var canBlockSender: Bool { false }\n    var canUnsubscribe: Bool { false }\n    func blockSender() {}\n    func unsubscribe() {}\n    func applyBlocks() async {}\n}'),
 (r"\bstruct\s+BlockedPane\b", 'struct BlockedPane: View { var body: some View { Text("Blocked senders").padding() } }'),
 (r"\bstruct\s+StatisticsView\b", 'struct StatisticsView: View { var body: some View { Text("Statistics").padding() } }'),
 (r"\bstruct\s+AnswersPane\b", 'struct AnswersPane: View { var body: some View { Text("Standard answers").padding() } }'),
]
others = "\n".join(p.read_text() for p in root.rglob("*.swift") if p.name != "Stubs.swift")
left = [v for k, v in stubs if not re.search(k, others)]
(root / "Views/Stubs.swift").write_text("import SwiftUI\nimport MailCompanionCore\n\n// Empty first forms of what no lane has written yet.\n\n" + "\n".join(left) + "\n")
print("stubs left:", len(left))
