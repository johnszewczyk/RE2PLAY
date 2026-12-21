import Foundation

// Emit raw interleaved PCM on stdout. The audit never writes into the source library.
guard let path = CommandLine.arguments.dropFirst().first else { throw CocoaError(.fileReadNoSuchFile) }
let url = URL(fileURLWithPath: path)
let samples: [Int16]
if url.pathExtension.uppercased() == "SAP" {
    samples = try RE2SAPDecoder.decode(data: Data(contentsOf: url)).samples
} else {
    guard CommandLine.arguments.count == 3, let offset = Double(CommandLine.arguments[2]),
          offset == 0 || offset == 1 else { throw CocoaError(.fileReadInvalidFileName) }
    samples = try RE2BGMSynthesizer.synthesize(file: BGMParser.parse(url: url),
                                              pitchOffset: offset, reverb: false).samples
}
FileHandle.standardOutput.write(samples.withUnsafeBytes { Data($0) })
