import SwiftUI

struct CustomView: View {
    @Environment(AppState.self) private var app

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                    switch app.currentRole {
                    case .customer:
                        AIAdvisorEntry()
                        RequestForm(forAgent: false)
                    case .agent:
                        AIAdvisorEntry()
                        RequestForm(forAgent: true)
                    case .admin:
                        AdminInbox()
                    }
                }
                .padding(.horizontal, Metrics.screenPadding)
                .padding(.bottom, 32)
            }
            .scrollDismissesKeyboard(.interactively)
            .pageBackground()
            .navigationTitle(Text(key: app.currentRole == .admin ? "custom.inbox" : "tab.custom"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if app.currentRole != .admin {
                    ToolbarItem(placement: .topBarTrailing) {
                        NavigationLink {
                            RequestList(titleKey: listTitleKey)
                        } label: {
                            Image(systemName: "tray.full")
                        }
                        .accessibilityLabel(Text(key: listTitleKey))
                    }
                }
            }
        }
    }

    private var listTitleKey: String {
        app.currentRole == .agent ? "custom.client_requests" : "custom.my_requests"
    }
}

// MARK: - Request form (customer & agent)

private struct RequestForm: View {
    @Environment(AppState.self) private var app
    let forAgent: Bool

    @State private var type: ServiceType = .app
    @State private var budget = RequestForm.budgets[1]
    @State private var timeline: Timeline = .threeMonths
    @State private var client = ""
    @State private var details = ""
    @State private var submitted = false
    @State private var filledByAI = false
    @FocusState private var focused: Bool

    static let budgets = ["< RM 5k", "RM 5k–20k", "RM 20k–50k", "RM 50k+"]
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    private var canSubmit: Bool {
        !details.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        (!forAgent || !client.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if filledByAI {
                Label { Text("ai.applied") } icon: { Image(systemName: "sparkles") }
                    .font(.footnote.weight(.medium))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Palette.control))
                    .transition(.opacity)
            }

            field("custom.type") {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(ServiceType.allCases) { item in
                        ServiceTile(type: item, isSelected: type == item) { type = item }
                    }
                }
            }

            field("custom.budget") {
                SegmentedBar(selection: $budget, options: Self.budgets) { $0 }
            }

            field("custom.timeline") {
                SegmentedBar(selection: $timeline, options: Timeline.allCases) { L($0.titleKey) }
            }

            if forAgent {
                field("custom.client") {
                    TextField("custom.client", text: $client)
                        .textContentType(.organizationName)
                        .padding(.horizontal, 20)
                        .frame(height: 52)
                        .background(Capsule().fill(Palette.surface))
                }
            }

            field("custom.details") {
                TextField("custom.details_placeholder", text: $details, axis: .vertical)
                    .lineLimit(4...8)
                    .focused($focused)
                    .padding(18)
                    .background(
                        RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                            .fill(Palette.surface)
                    )
            }

            Button(action: submit) {
                Text("custom.submit")
            }
            .buttonStyle(.primaryCapsule)
            .disabled(!canSubmit)
        }
        .onAppear(perform: applyDraft)
        .onChange(of: app.customDraft) { applyDraft() }
        .sensoryFeedback(.success, trigger: submitted)
        .alert(Text("custom.submitted"), isPresented: $submitted) {
            Button { } label: { Text("common.done") }
        } message: {
            Text("custom.sub")
        }
    }

    private func field<Content: View>(_ titleKey: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(key: titleKey)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            content()
        }
    }

    /// Takes the brief from the AI advisor into the form fields.
    private func applyDraft() {
        guard let draft = app.customDraft else { return }
        withAnimation(.snappy) {
            type = draft.serviceType
            if Self.budgets.contains(draft.budget) { budget = draft.budget }
            timeline = draft.timelineValue
            details = draft.details
            filledByAI = true
        }
        app.customDraft = nil
    }

    private func submit() {
        filledByAI = false
        focused = false
        withAnimation {
            app.submitRequest(type: type, budget: budget, details: details, client: forAgent ? client : nil)
        }
        details = ""
        client = ""
        submitted = true
    }
}

private struct ServiceTile: View {
    let type: ServiceType
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: type.symbol)
                    .font(.title3)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(isSelected ? Palette.inkContrast.opacity(0.15) : Palette.background))
                Text(key: type.titleKey)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(isSelected ? Palette.inkContrast : Palette.ink)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .fill(isSelected ? Palette.ink : Palette.surface)
            )
            .contentShape(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.2), value: isSelected)
        .sensoryFeedback(.selection, trigger: isSelected)
    }
}

// MARK: - Lists

private struct RequestList: View {
    @Environment(AppState.self) private var app
    let titleKey: String

    var body: some View {
        Group {
            if app.visibleRequests.isEmpty {
                ContentUnavailableView(LocalizedStringKey("custom.empty"), systemImage: "tray")
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(app.visibleRequests) { request in
                            RequestCard(request: request)
                        }
                    }
                    .padding(.horizontal, Metrics.screenPadding)
                    .padding(.vertical, 12)
                }
            }
        }
        .pageBackground()
        .navigationTitle(Text(key: titleKey))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct AdminInbox: View {
    @Environment(AppState.self) private var app
    @State private var filter: RequestStatus?

    private var items: [CustomRequest] {
        app.requests.filter { filter == nil || $0.status == filter }
    }

    var body: some View {
        SegmentedBar(selection: $filter, all: RequestStatus.allCases) { L($0.titleKey) }

        if items.isEmpty {
            ContentUnavailableView(LocalizedStringKey("custom.empty"), systemImage: "tray")
        } else {
            ForEach(items) { request in
                RequestCard(request: request, showsAdminActions: true)
            }
        }
    }
}

private struct RequestCard: View {
    @Environment(AppState.self) private var app
    let request: CustomRequest
    var showsAdminActions = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: request.type.symbol)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Palette.background))
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: request.title)
                        .font(.subheadline.weight(.semibold))
                    Text(verbatim: "\(request.client) · \(request.budget)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(verbatim: Format.date(request.date))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                Spacer(minLength: 8)
                StatusBadge(titleKey: request.status.titleKey, color: request.status.color)
            }

            if showsAdminActions {
                switch request.status {
                case .new:
                    Button {
                        withAnimation { app.setStatus(.quoting, for: request) }
                    } label: {
                        Text("custom.quote")
                    }
                    .buttonStyle(.secondaryCapsuleCompact)
                case .quoting:
                    HStack(spacing: 10) {
                        Spacer()
                        Button {
                            withAnimation { app.setStatus(.rejected, for: request) }
                        } label: { Image(systemName: "xmark") }
                        .buttonStyle(.circleIcon(size: 40))
                        .accessibilityLabel(Text("common.reject"))
                        Button {
                            withAnimation { app.setStatus(.approved, for: request) }
                        } label: { Image(systemName: "checkmark") }
                        .buttonStyle(.circleIcon(size: 40, filled: true))
                        .accessibilityLabel(Text("common.approve"))
                    }
                case .approved, .rejected:
                    EmptyView()
                }
            }
        }
        .card()
    }
}
