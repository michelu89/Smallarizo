import SwiftUI

enum Design {
    enum Spacing {
        static let tight: CGFloat = 4
        static let small: CGFloat = 8
        static let regular: CGFloat = 12
        static let large: CGFloat = 16
    }

    enum Radius {
        static let panel: CGFloat = 24
        static let hero: CGFloat = 18
        static let card: CGFloat = 14
        static let thumbnail: CGFloat = 10
    }

    static let panelWidth: CGFloat = 296

    enum Motion {
        static let standard: Animation = .smooth(duration: 0.3)
        static let quick: Animation = .smooth(duration: 0.16)
    }
}

extension View {
    func cardBackground(cornerRadius: CGFloat = Design.Radius.card) -> some View {
        background(.fill.quaternary, in: .rect(cornerRadius: cornerRadius, style: .continuous))
    }
}
