import SwiftUI

struct NotificationsView: View {
    @Environment(AppState.self) private var app

    var body: some View {
        Group {
            if app.notifications.isEmpty {
                ContentUnavailableView(LocalizedStringKey("notifications.empty"), systemImage: "bell.slash")
            } else {
                List {
                    Section {
                        ForEach(app.notifications) { item in
                            Button {
                                withAnimation { app.markRead(item) }
                            } label: {
                                row(item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .listRowBackground(Palette.surface)
                }
                .monochromeList()
            }
        }
        .pageBackground()
        .navigationTitle(Text("me.notifications"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    withAnimation { app.markAllRead() }
                } label: {
                    Image(systemName: "checkmark.circle")
                }
                .disabled(app.unreadCount == 0)
                .accessibilityLabel(Text("notifications.mark_all"))
            }
        }
    }

    private func row(_ item: AppNotification) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: item.symbol)
                .font(.callout.weight(.semibold))
                .foregroundStyle(item.isRead ? Palette.ink : Palette.inkContrast)
                .frame(width: 40, height: 40)
                .background(Circle().fill(item.isRead ? Palette.background : Palette.ink))
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: item.title)
                    .font(.subheadline.weight(item.isRead ? .regular : .semibold))
                    .foregroundStyle(item.isRead ? .secondary : .primary)
                if let body = item.body {
                    Text(verbatim: body)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Text(verbatim: Format.relative(item.date))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
            if !item.isRead {
                Circle().fill(Color.red).frame(width: 8, height: 8).padding(.top, 6)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}
