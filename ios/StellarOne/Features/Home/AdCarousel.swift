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
        case .link(let url):
            Link(destination: url) { AdBannerView(ad: ad) }
                .buttonStyle(.plain)
        case nil:
            AdBannerView(ad: ad)
        }
    }
}

/// A so_banners row: remote image with the localized title over a scrim.
struct AdBannerView: View {
    let ad: AdBanner

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [Color(hex: 0x05060F), Color(hex: 0x1B1446)], startPoint: .topLeading, endPoint: .bottomTrailing)

            AsyncImage(url: ad.imageURL) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Color.clear
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

            if !ad.title.isEmpty {
                LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 10) {
                    Text(verbatim: ad.title)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                    if ad.target != nil {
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
                }
                .padding(22)
            }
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
