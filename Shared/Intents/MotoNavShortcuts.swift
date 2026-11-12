import AppIntents

struct MotoNavShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: NavigateToPlaceIntent(),
            phrases: [
                "Chỉ đường tới \(\.$place) bằng \(.applicationName)",
                "Dẫn đường tới \(\.$place) với \(.applicationName)",
                "\(.applicationName) đi tới \(\.$place)",
            ],
            shortTitle: "Chỉ đường",
            systemImageName: "arrow.triangle.turn.up.right.diamond.fill"
        )
        AppShortcut(
            intent: NavigationStatusIntent(),
            phrases: [
                "Còn bao xa trên \(.applicationName)",
                "\(.applicationName) còn bao lâu nữa",
            ],
            shortTitle: "Còn bao xa",
            systemImageName: "clock"
        )
        AppShortcut(
            intent: StopNavigationIntent(),
            phrases: [
                "Kết thúc dẫn đường \(.applicationName)",
                "Dừng \(.applicationName)",
            ],
            shortTitle: "Kết thúc",
            systemImageName: "xmark.circle"
        )
        #if os(iOS)
        AppShortcut(
            intent: NearbyIntent(),
            phrases: [
                "Tìm \(\.$kind) gần đây bằng \(.applicationName)",
                "\(.applicationName) tìm \(\.$kind)",
            ],
            shortTitle: "Quanh đây",
            systemImageName: "mappin.and.ellipse"
        )
        #endif
    }
}
