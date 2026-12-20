import Foundation

/// Vorbis comment metadata container for FLAC files.
public struct FLACMetadata {
    public let title: String
    public let artist: String
    public let album: String
    public let albumArtist: String
    public let trackNumber: String
    public let date: String
    public let genre: String
    public let comment: String
    public let location: String
    public let mood: String
    public let notes: String

    public init(
        title: String,
        artist: String = "Masami Ueda, Shusaku Uchiyama, Syun Nishigaki",
        album: String = "Resident Evil 2 (1998) Original Game Audio",
        albumArtist: String = "Capcom Sound Team",
        trackNumber: String,
        date: String = "1998",
        genre: String = "Soundtrack",
        comment: String = "",
        location: String = "",
        mood: String = "",
        notes: String = ""
    ) {
        self.title = title
        self.artist = artist
        self.album = album
        self.albumArtist = albumArtist
        self.trackNumber = trackNumber
        self.date = date
        self.genre = genre
        self.comment = comment
        self.location = location
        self.mood = mood
        self.notes = notes
    }
}

/// FLAC encoder executing level 8 maximum compression with full Vorbis comment tagging.
public enum FLACExporter {
    public static func encode(
        wavURL: URL,
        destinationURL: URL,
        metadata: FLACMetadata
    ) throws {
        let fm = FileManager.default

        // 1. Check for official flac CLI binary
        let flacCandidates = [
            "/opt/homebrew/bin/flac",
            "/usr/local/bin/flac",
            "/usr/bin/flac"
        ]
        var flacPath: String?
        for candidate in flacCandidates {
            if fm.isExecutableFile(atPath: candidate) {
                flacPath = candidate
                break
            }
        }

        if let flacPath = flacPath {
            var args = [
                "-8", "--silent", // Maximum compression, without progress chatter
                "--force",
                "-o", destinationURL.path,
                "-T", "TITLE=\(metadata.title)",
                "-T", "ARTIST=\(metadata.artist)",
                "-T", "ALBUM=\(metadata.album)",
                "-T", "ALBUMARTIST=\(metadata.albumArtist)",
                "-T", "TRACKNUMBER=\(metadata.trackNumber)",
                "-T", "DATE=\(metadata.date)",
                "-T", "GENRE=\(metadata.genre)"
            ]
            if !metadata.comment.isEmpty {
                args.append(contentsOf: ["-T", "COMMENT=\(metadata.comment)"])
            }
            if !metadata.location.isEmpty {
                args.append(contentsOf: ["-T", "LOCATION=\(metadata.location)"])
            }
            if !metadata.mood.isEmpty {
                args.append(contentsOf: ["-T", "MOOD=\(metadata.mood)"])
            }
            if !metadata.notes.isEmpty {
                args.append(contentsOf: ["-T", "DESCRIPTION=\(metadata.notes)"])
            }
            args.append(wavURL.path)

            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: flacPath)
            proc.arguments = args
            let pipe = Pipe()
            proc.standardError = pipe
            try proc.run()
            let errData = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            if proc.terminationStatus != 0 {
                let errMsg = String(data: errData, encoding: .utf8) ?? "Unknown FLAC error"
                throw NSError(domain: "FLACExporter", code: Int(proc.terminationStatus), userInfo: [NSLocalizedDescriptionKey: "FLAC -8 encoding failed: \(errMsg)"])
            }
            return
        }

        // 2. Fallback to FFmpeg if flac CLI is absent
        let ffmpegCandidates = [
            "/opt/homebrew/bin/ffmpeg",
            "/usr/local/bin/ffmpeg",
            "/usr/bin/ffmpeg"
        ]
        var ffmpegPath: String?
        for candidate in ffmpegCandidates {
            if fm.isExecutableFile(atPath: candidate) {
                ffmpegPath = candidate
                break
            }
        }

        if let ffmpegPath = ffmpegPath {
            var args = [
                "-y", "-nostats", "-loglevel", "error",
                "-i", wavURL.path,
                "-c:a", "flac",
                "-compression_level", "8",
                "-metadata", "title=\(metadata.title)",
                "-metadata", "artist=\(metadata.artist)",
                "-metadata", "album=\(metadata.album)",
                "-metadata", "album_artist=\(metadata.albumArtist)",
                "-metadata", "track=\(metadata.trackNumber)",
                "-metadata", "date=\(metadata.date)",
                "-metadata", "genre=\(metadata.genre)"
            ]
            if !metadata.comment.isEmpty {
                args.append(contentsOf: ["-metadata", "comment=\(metadata.comment)"])
            }
            if !metadata.location.isEmpty {
                args.append(contentsOf: ["-metadata", "location=\(metadata.location)"])
            }
            if !metadata.notes.isEmpty {
                args.append(contentsOf: ["-metadata", "description=\(metadata.notes)"])
            }
            args.append(destinationURL.path)

            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: ffmpegPath)
            proc.arguments = args
            let pipe = Pipe()
            proc.standardError = pipe
            try proc.run()
            let errData = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            if proc.terminationStatus != 0 {
                let errMsg = String(data: errData, encoding: .utf8) ?? "Unknown FFmpeg error"
                throw NSError(domain: "FLACExporter", code: Int(proc.terminationStatus), userInfo: [NSLocalizedDescriptionKey: "FFmpeg FLAC encoding failed: \(errMsg)"])
            }
            return
        }

        // 3. Fallback to macOS native afconvert
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/afconvert")
        proc.arguments = ["-f", "flac", "-d", "flac", wavURL.path, destinationURL.path]
        try proc.run()
        proc.waitUntilExit()
        if proc.terminationStatus != 0 {
            throw NSError(domain: "FLACExporter", code: Int(proc.terminationStatus), userInfo: [NSLocalizedDescriptionKey: "afconvert FLAC encoding failed"])
        }
    }
}
