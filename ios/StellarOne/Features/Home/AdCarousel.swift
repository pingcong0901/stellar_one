import SwiftUI
import Combine

/// Auto-advancing ad slots at the top of Home.
struct AdCarousel: View {
    @Environment(AppState.self) private var app
    let ads: [AdBanner]
    @State private var index = 0
    @State private var isInteracting = false

    private let timer = Timer.publish(every: 4.5, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 12) {
            TabView(selection: $index) {
                ForEach(Array(ads.enumerated()), id: \.element.id) { offset, ad in
                    slot(for: ad)
                        .tag(offset)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 176)
            .clipShape(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
            .simultaneousGesture(
                DragGesture()
                    .onChanged { _ in isInteracting = true }
                    .onEnded { _ in isInteracting = false }
            )
            .onReceive(timer) { _ in
                guard !isInteracting, ads.count > 1 else { return }
                withAnimation(.smooth) { index = (index + 1) % ads.count }
            }

            PageIndicator(count: ads.count, index: index)
        }
    }

    @ViewBuilder
    private func slot(for ad: AdBanner) -> some View {
        switch ad.target {
        case .product(let id):
            if let product = app.products.first(where: { $0.id == id }) {
                NavigationLink(value: product) { AdBannerView(ad: ad) }
                    .buttonStyle(.plain)
            } else {
                AdBannerView(ad: ad)
            }
        case .tab(let tab):
            Button { app.selectedTab = tab } label: { AdBannerView(ad: ad) }
                .buttonStyle(.plain)
        }
    }
}

struct AdBannerView: View {
    let ad: AdBanner

    var body: some View {
        ZStack(alignment: .leading) {
            LinearGradient(
                colors: ad.colors.map(Color.init(hex:)),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Image(systemName: ad.symbol)
                .font(.system(size: 120, weight: .ultraLight))
                .foregroundStyle(.white.opacity(0.14))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                .padding(.trailing, 12)
                .offset(y: 18)

            VStack(alignment: .leading, spacing: 10) {
                Text(key: ad.badgeKey)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color(hex: 0x1A1300))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color(hex: 0xF2C14E)))
                Text(key: ad.titleKey)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                HStack(spacing: 6) {
                    Text("ad.cta")
                    Image(systemName: "arrow.right")
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.black)
                .padding(.horizontal, 16)
                .frame(height: 36)
                .background(Capsule().fill(.white))
            }
            .padding(22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
    }
}

/// Capsule for the current page, dots for the rest.
struct PageIndicator: View {
    let count: Int
    let index: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i == index ? Palette.ink : Color.secondary.opacity(0.3))
                    .frame(width: i == index ? 18 : 6, height: 6)
            }
        }
        .animation(.snappy, value: index)
        .accessibilityHidden(true)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
