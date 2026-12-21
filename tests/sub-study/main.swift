import Foundation

// Render raw samples from a selected sequence, optionally using a different local VAB.
let args = CommandLine.arguments
guard args.count >= 2 else { throw CocoaError(.fileReadInvalidFileName) }
let url = URL(fileURLWithPath: args[1])
let samples: [Int16]
if url.pathExtension.uppercased() == "SAP" {
    samples = try RE2SAPDecoder.decode(data: Data(contentsOf: url)).samples
} else {
    let file = try BGMParser.parse(url: url)
    guard args.count >= 3, let i = Int(args[2]), file.sequences.indices.contains(i) else {
        throw CocoaError(.fileReadCorruptFile)
    }
    let bank = args.count == 4 ? try BGMParser.parse(url: URL(fileURLWithPath: args[3])) : file
    let source = BGMFile(url: bank.url, sequences: file.sequences, vabs: bank.vabs, index: bank.index)
    let study = ProcessInfo.processInfo.environment["RE2PLAY_STUDY_PITCH"] == "1"
    samples = try RE2BGMSynthesizer.synthesize(file: source, seqIndex: i, reverb: false,
                                              pitchModel: study ? .study : .standard).samples
}
FileHandle.standardOutput.write(samples.withUnsafeBytes { Data($0) })
