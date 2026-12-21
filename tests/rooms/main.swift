import Foundation

let root = URL(fileURLWithPath: CommandLine.arguments[1])
let files = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
let rooms = RoomCatalog.shared.build(
  files: files.filter { $0.pathExtension == "BGM" },
  recordings: files.filter { $0.pathExtension == "SAP" })
let out = FileHandle.standardOutput
func emit(_ fields: [String]) {
  out.write(Data((fields.joined(separator: "\t") + "\n").utf8))
}
var seen = Set<String>()
for var room in rooms {
  let layersOnly = ProcessInfo.processInfo.environment["ROOM_SOLO"] == "1"
  let original = room.selected
  for index in layersOnly ? Array(room.layers.indices) : [-1] + Array(room.presets.indices) {
    if layersOnly {
      room.apply(-2)
      for i in room.layers.indices { room.layers[i].active = i == index }
    } else {
      room.apply(index)
    }
    guard room.audible else { continue }
    let active = room.layers.filter(\.audible)
    let key = room.stateKey
    let references = Set(active.flatMap(\.references)).sorted()
    if !seen.insert(key).inserted { continue }
    let pcm = try room.render(reverb: false, loopCount: 1).samples
    emit([
      room.id, layersOnly ? "Solo" : index == -1 ? "Entry" : room.presets[index].label, key,
      references.joined(separator: ","),
      String(pcm.count * 2), String(original == index),
    ])
    pcm.withUnsafeBytes { out.write(Data($0)) }
  }
}
FileHandle.standardError.write(Data("Rooms \(rooms.count), audible states \(seen.count)\n".utf8))
