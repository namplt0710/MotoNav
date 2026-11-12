public enum VoiceLanguage: String, Codable, CaseIterable, Sendable {
    case vietnamese = "vi"
    case english = "en"
}

public enum VoiceDevice: String, Codable, CaseIterable, Sendable {
    case phone, watch
}

public struct NavSettings: Codable, Hashable, Sendable {
    public static let earlyRange = 50...300

    public var earlyHapticDistance: Int
    public var nowHapticDistance: Int
    public var voiceEnabled: Bool
    public var voiceLanguage: VoiceLanguage
    /// Thiết bị đọc chỉ dẫn, tránh cả iPhone và đồng hồ cùng đọc.
    public var voiceDevice: VoiceDevice
    public var autoSaveParking: Bool
    public var home: Place?
    public var work: Place?

    public init(
        earlyHapticDistance: Int = 100, nowHapticDistance: Int = 25,
        voiceEnabled: Bool = true, voiceLanguage: VoiceLanguage = .vietnamese, voiceDevice: VoiceDevice = .phone,
        autoSaveParking: Bool = true, home: Place? = nil, work: Place? = nil
    ) {
        self.earlyHapticDistance = min(max(earlyHapticDistance, Self.earlyRange.lowerBound), Self.earlyRange.upperBound)
        self.nowHapticDistance = nowHapticDistance
        self.voiceEnabled = voiceEnabled
        self.voiceLanguage = voiceLanguage
        self.voiceDevice = voiceDevice
        self.autoSaveParking = autoSaveParking
        self.home = home
        self.work = work
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = NavSettings()
        self.init(
            earlyHapticDistance: try c.decodeIfPresent(Int.self, forKey: .earlyHapticDistance) ?? defaults.earlyHapticDistance,
            nowHapticDistance: try c.decodeIfPresent(Int.self, forKey: .nowHapticDistance) ?? defaults.nowHapticDistance,
            voiceEnabled: try c.decodeIfPresent(Bool.self, forKey: .voiceEnabled) ?? defaults.voiceEnabled,
            voiceLanguage: try c.decodeIfPresent(VoiceLanguage.self, forKey: .voiceLanguage) ?? defaults.voiceLanguage,
            voiceDevice: try c.decodeIfPresent(VoiceDevice.self, forKey: .voiceDevice) ?? defaults.voiceDevice,
            autoSaveParking: try c.decodeIfPresent(Bool.self, forKey: .autoSaveParking) ?? defaults.autoSaveParking,
            home: try c.decodeIfPresent(Place.self, forKey: .home),
            work: try c.decodeIfPresent(Place.self, forKey: .work)
        )
    }
}
