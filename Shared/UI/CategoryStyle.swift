import MotoNavCore
import SwiftUI

extension CategoryColor {
    var color: Color {
        switch self {
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .teal: .teal
        case .blue: .blue
        case .purple: .purple
        case .pink: .pink
        }
    }
}

enum CategoryStyle {
    static let symbols = [
        "bookmark.fill", "star.fill", "heart.fill", "house.fill", "briefcase.fill", "fork.knife",
        "cup.and.saucer.fill", "cart.fill", "fuelpump.fill", "wrench.and.screwdriver.fill", "bed.double.fill", "flag.fill",
        "mountain.2.fill", "camera.fill", "graduationcap.fill", "cross.case.fill",
    ]
}

struct CategoryIcon: View {
    let category: PlaceCategory
    var size: CGFloat = 30

    var body: some View {
        Image(systemName: category.symbol)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(category.color.color, in: .circle)
    }
}
