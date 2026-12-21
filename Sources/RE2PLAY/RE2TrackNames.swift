import Foundation

/// Canonical OST track names and locations for Resident Evil 2 PC-CDROM audio.
public enum RE2TrackNames {
    public static let titles: [String: String] = [
        // Main themes
        "MAIN00": "Police Station (Main Hall / Common Ambient)",
        "MAIN01": "The Front Hall (Scenario A Intro / Staircase)",
        "MAIN02": "The Library",
        "MAIN03": "The Basement of Police Station",
        "MAIN04": "Police Station (Small Corridor)",
        "MAIN05": "The Front Hall",
        "MAIN06": "Police Station (West Wing Office)",
        "MAIN07": "The First Floor",
        "MAIN08": "The Second Floor",
        "MAIN09": "Police Station (Waiting Room / East Wing)",
        "MAIN0A": "Sherry's Theme",
        "MAIN0B": "The 1st Malformation of G (Early)",
        "MAIN0C": "Secure Place (Save Room Theme)",
        "MAIN0D": "Leon with Claire",
        "MAIN0E": "The Marshalling Yard (The First Half)",
        "MAIN0F": "Sewers (Upper Area)",
        "MAIN10": "The 1st Malformation of G",
        "MAIN11": "Escape from Laboratory",
        "MAIN12": "The 3rd Malformation of G",
        "MAIN13": "The Marshalling Yard (The Second Half)",
        "MAIN14": "Laboratory (Corridor)",
        "MAIN15": "Laboratory (Main Shaft)",
        "MAIN16": "Laboratory (Sub-Level)",
        "MAIN17": "Laboratory (Power Plant / Generator)",
        "MAIN18": "Laboratory (Culture Room / B4F)",
        "MAIN19": "Laboratory (Security Room)",
        "MAIN1A": "Marshalling Yard (Turntable)",
        "MAIN1B": "Laboratory (Emergency Area)",
        "MAIN1C": "Sewers (Waterway)",
        "MAIN1D": "Sewers (Main Tunnel)",
        "MAIN1E": "T-A (Tyrant Theme)",
        "MAIN1F": "Marshalling Yard (Warehouse)",
        "MAIN20": "Sewers (Control Room)",
        "MAIN21": "Laboratory (Elevator)",
        "MAIN22": "The Underground Laboratory",
        "MAIN23": "Laboratory (Ventilation)",
        "MAIN24": "Laboratory (Waste Disposal)",
        "MAIN25": "Laboratory (Cable Car / Tunnel)",
        "MAIN26": "Sewers (Treatment Plant)",
        "MAIN27": "Laboratory (Passage)",
        "MAIN28": "Laboratory (Underground Tunnel)",
        "MAIN29": "Laboratory (Central Area)",
        "MAIN2A": "And After That...",
        "MAIN2B": "Prologue",
        "MAIN2C": "Police Station (Night / Rain)",
        "MAIN30": "Laboratory (Escape Route)",
        "MAIN31": "Self-Destruct Sequence",
        "MAIN33": "Laboratory (Escape Tunnel)",
        "MAIN34": "Laboratory (Platform)",
        "MAIN35": "Sewers (Passage Alt)",
        "MAIN36": "Laboratory (Corridor Alt)",
        "MAIN37": "Police Station (Night Corridor)",
        "MAIN38": "Laboratory (Ventilation Alt)",
        "MAIN39": "Emergency Evacuation",
        "MAIN3D": "Prologue (Alt VAB)",
        "MAIN3E": "Laboratory (Escape Route Alt)",

        // Sub cutscenes & events
        "SUB_00": "Scenario A Intro (Street Encounter)",
        "SUB_01": "Meeting Sherry",
        "SUB_02": "Police Station (Rear Entrance)",
        "SUB_03": "Police Station (East Wing Corridor)",
        "SUB_04": "Police Station (Briefing)",
        "SUB_05": "Police Station (Interview)",
        "SUB_06": "Police Station (Press Room)",
        "SUB_07": "Police Station (East Hall)",
        "SUB_08": "Police Station (Corridor Alt)",
        "SUB_09": "Sewers (Encounter)",
        "SUB_0A": "Police Station (Discovery)",
        "SUB_0B": "Police Station (Basement Passage)",
        "SUB_0C": "Police Station (Morgue)",
        "SUB_0D": "Police Station (Holding Cells)",
        "SUB_0E": "Police Station (Investigation)",
        "SUB_0F": "Police Station (Interrogation)",
        "SUB_10": "Police Station (Corridor Event)",
        "SUB_11": "Police Station (Secret Passage)",
        "SUB_12": "Police Station (Chief's Office)",
        "SUB_13": "Police Station (Clock Tower)",
        "SUB_14": "Police Station (Roof / Helipad)",
        "SUB_15": "Ada's Theme",
        "SUB_16": "Sewers (Entrance Event)",
        "SUB_17": "Sewers (Confrontation)",
        "SUB_18": "Sewers (Waterway Event)",
        "SUB_19": "Sewers (Ventilation)",
        "SUB_1A": "Marshalling Yard (Train Departure)",
        "SUB_1B": "Sewers (Waste Pool)",
        "SUB_1C": "Sewers (Lower Junction)",
        "SUB_1D": "Marshalling Yard (Gate Event)",
        "SUB_1E": "Marshalling Yard (Turntable Event)",
        "SUB_1F": "Marshalling Yard (Control Room)",
        "SUB_20": "Marshalling Yard (Departure Alt)",
        "SUB_21": "Laboratory (Arrival)",
        "SUB_22": "Laboratory (Security Corridor)",
        "SUB_23": "Laboratory (Cold Storage)",
        "SUB_24": "The 2nd Malformation of G",
        "SUB_25": "One More Kiss",
        "SUB_26": "Sherry's Theme (Variation)",
        "SUB_27": "Laboratory (Control Platform)",
        "SUB_28": "Good Bye, Leon...",
        "SUB_29": "Laboratory (Annette Event)",
        "SUB_2A": "Is Ada Spy!",
        "SUB_2B": "Is Ada Spy! (Alt)",
        "SUB_2C": "Laboratory (Elevator Event)",
        "SUB_2D": "Laboratory (Hangar)",
        "SUB_2E": "Laboratory (Central Lift)",
        "SUB_2F": "Laboratory (Final Gate)",
        "SUB_30": "The 3rd Malformation of G (Alt)",
        "SUB_31": "Laboratory (Power Core)",
        "SUB_32": "Laboratory (Core Reactor Event)",
        "SUB_33": "Laboratory (Escape Corridor)",
        "SUB_34": "Laboratory (Final Confrontation)",
        "SUB_35": "Laboratory (Ada Event)",
        "SUB_36": "Laboratory (Shaft Event)",
        "SUB_37": "Police Station (Ambient Cutscene)",
        "SUB_38": "Laboratory (Chamber)",
        "SUB_39": "Laboratory (Passage Event)",
        "SUB_3E": "Laboratory (Self-Destruct Start)",
    ]

    public static func title(for baseName: String) -> String? {
        let key = baseName.uppercased()
            .replacingOccurrences(of: ".BGM", with: "")
            .replacingOccurrences(of: ".SAP", with: "")
        if let direct = titles[key] { return direct }
        let noUnder = key.replacingOccurrences(of: "_", with: "")
        for (k, v) in titles {
            if k.replacingOccurrences(of: "_", with: "") == noUnder { return v }
        }
        return nil
    }

    public struct TrackMeta {
        public let location: String
        public let mood: String
        public let notes: String
        var isSpecificLocation: Bool = true
    }

    public static func meta(for baseName: String) -> TrackMeta {
        let key = baseName.uppercased()
            .replacingOccurrences(of: ".BGM", with: "")
            .replacingOccurrences(of: ".SAP", with: "")

        switch key {
        case "MAIN0C":
            return TrackMeta(
                location: "R.P.D. & Lab Save Rooms",
                mood: "Serene & Haunting",
                notes: "The iconic sanctuary theme featuring gentle electric piano and warm synthesized strings. Offers brief relief from the horrors of Raccoon City beside item boxes and typewriters."
            )
        case "MAIN05":
            return TrackMeta(
                location: "R.P.D. Main Hall",
                mood: "Tense & Grand",
                notes: "The solemn orchestral cadence of the cavernous converted museum entrance hall with the central statue of the goddess."
            )
        case "MAIN00":
            return TrackMeta(
                location: "R.P.D. Corridors",
                mood: "Claustrophobic Dread",
                notes: "Dark, droning industrial soundscapes played as players navigate blood-stained corridors and barricaded police office windows."
            )
        case "MAIN02":
            return TrackMeta(
                location: "R.P.D. Library (2F/3F)",
                mood: "Cryptic & Mysterious",
                notes: "Atmospheric strings and bells accompanying the multi-tier puzzle room where the player uncovers the Bishop plug."
            )
        case "MAIN03":
            return TrackMeta(
                location: "B1F Generator & Kennels",
                mood: "Oppressive Industrial",
                notes: "Subterranean acoustic dread playing through concrete halls leading to the dog kennels, autopsies, and substation."
            )
        case "MAIN0A":
            return TrackMeta(
                location: "R.P.D. / Sewer Junction",
                mood: "Tender & Melancholic",
                notes: "A fragile, poignant musical motif reflecting the innocence of 12-year-old Sherry Birkin alone in the outbreak."
            )
        case "MAIN10":
            return TrackMeta(
                location: "B1F Water Treatment",
                mood: "Violent Mutation",
                notes: "Frantic percussion and screaming orchestral cues scoring the boss encounter against Dr. William Birkin's initial G-1 mutation."
            )
        case "MAIN1E":
            return TrackMeta(
                location: "Scenario B Corridors",
                mood: "Relentless Pursuit",
                notes: "The heavy, thudding war march of Umbrella's bioweapon T-00 (Mr. X) relentlessly hunting the player through doors."
            )
        case "MAIN22":
            return TrackMeta(
                location: "Umbrella Underground Lab",
                mood: "Cold & Clinical",
                notes: "Sterile synthesizer pads echoing through the subterranean research complex where the G-Virus was synthesized."
            )
        case "MAIN31":
            return TrackMeta(
                location: "Emergency Escape Route",
                mood: "Frenetic Countdown",
                notes: "High-bpm orchestral rush as klaxons blare and the underground research complex initiates emergency self-destruction."
            )
        case "SUB_15":
            return TrackMeta(
                location: "Sewer Treatment Area",
                mood: "Enigmatic & Romantic",
                notes: "Sensuous, shadowy saxophone and string motif accompanying the mysterious investigator Ada Wong."
            )
        case "SUB_28":
            return TrackMeta(
                location: "Central Shaft Bridge",
                mood: "Tragic & Heartbreaking",
                notes: "Soaring dramatic score accompanying Ada's farewell to Leon before her fall into the abyss."
            )
        default:
            let loc: String
            if key.contains("MAIN0") || key.contains("MAIN1") || key.contains("SUB_0") || key.contains("SUB_1") {
                loc = "R.P.D. Police Department"
            } else if key.contains("MAIN2") || key.contains("SUB_2") {
                loc = "Sewers & Underground Facilities"
            } else {
                loc = "Umbrella Underground Laboratory"
            }
            return TrackMeta(
                location: loc,
                mood: "Survival Horror Atmosphere",
                notes: "Original Resident Evil 2 sound cue composed by Masami Ueda, Shusaku Uchiyama, and Shun Nishigaki.",
                isSpecificLocation: false
            )
        }
    }
}
