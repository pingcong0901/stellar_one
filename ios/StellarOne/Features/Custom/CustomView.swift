import SwiftUI

struct CustomView: View {
    @Environment(AppState.self) private var app

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                    switch app.currentRole {
                    case .customer:
                        RequestForm(forAgent: false)
                    case .agent:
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

    @State private var timeline: Timeline = .threeMonths
    @State private var budgetMin = ""
    @State private var budgetMax = ""
    @State private var client = ""
    @State private var details = ""
    @State private var submitted = false
    @State private var sending = false
    @State private var failed = false
    @FocusState private var focused: Bool

    private var minRM: Int? { Int(budgetMin) }
    private var maxRM: Int? { Int(budgetMax) }
    private var budgetValid: Bool {
        guard let minRM, let maxRM else { return true }
        return minRM <= maxRM
    }

    private var canSubmit: Bool {
        !sending && budgetValid &&
        (!app.featureSelection.isEmpty || !details.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) &&
        (!forAgent || !client.isEmpty)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            field("custom.pick") {
                Text("custom.pick_hint")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                FeatureGroupGrid()
            }

            SelectedFeaturesCard()

            field("custom.budget") {
                HStack(spacing: 10) {
                    budgetField("custom.budget_min", text: $budgetMin)
                    Text(verbatim: "–").foregroundStyle(.secondary)
                    budgetField("custom.budget_max", text: $budgetMax)
                }
                if !budgetValid {
                    Text("custom.budget_invalid").font(.footnote).foregroundStyle(.red)
                }
            }

            field("custom.timeline") {
                SegmentedBar(selection: $timeline, options: Timeline.allCases) { L($0.titleKey) }
            }

            if forAgent {
                // Agents submit for a customer assigned to them (RLS checks so_agent_customers).
                field("custom.client") {
                    if app.agentCustomers.isEmpty {
                        Text(verbatim: "—").foregroundStyle(.secondary)
                    } else {
                        Picker("custom.client", selection: $client) {
                            Text(verbatim: "—").tag("")
                            ForEach(app.agentCustomers, id: \.self) { id in
                                Text(verbatim: app.customerNames[id] ?? customerLabel(id)).tag(id)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(.primary)
                    }
                }
            }

            field("custom.notes") {
                TextField("custom.notes_placeholder", text: $details, axis: .vertical)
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
            if failed {
                Text("common.error").font(.footnote).foregroundStyle(.red)
            }
        }
        .sensoryFeedback(.success, trigger: submitted)
        .alert(Text("custom.submitted"), isPresented: $submitted) {
            Button { } label: { Text("common.done") }
        } message: {
            Text("custom.sub")
        }
    }

    /// "RM ____" capsule taking whole ringgit only.
    private func budgetField(_ placeholderKey: String, text: Binding<String>) -> some View {
        HStack(spacing: 6) {
            Text(verbatim: "RM").foregroundStyle(.secondary)
            TextField(LocalizedStringKey(placeholderKey), text: text)
                .keyboardType(.numberPad)
                .focused($focused)
                .onChange(of: text.wrappedValue) { _, value in
                    let digits = String(value.filter(\.isNumber).prefix(9))
                    if digits != value { text.wrappedValue = digits }
                }
        }
        .padding(.horizontal, 18)
        .frame(height: 50)
        .background(Capsule().fill(Palette.surface))
    }

    private func field<Content: View>(_ titleKey: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(key: titleKey)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            content()
        }
    }

    private func submit() {
        focused = false
        sending = true
        failed = false
        Task {
            let ok = await app.submitRequest(timeline: timeline, budgetMin: minRM, budgetMax: maxRM,
                                             details: details, customerId: forAgent ? client : nil)
            sending = false
            if ok {
                details = ""
                client = ""
                budgetMin = ""
                budgetMax = ""
                submitted = true
            } else {
                failed = true
            }
        }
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

    private var itemsLine: String {
        let names = request.items.prefix(3).map { $0.name.current + ($0.qty > 1 ? " ×\($0.qty)" : "") }.joined(separator: " · ")
        let more = request.items.count - 3
        return more > 0 ? names + " " + L("custom.items_more", more) : names
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: request.type.symbol)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Palette.background))
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: request.title)
                        .font(.subheadline.weight(.semibold))
                    Text(verbatim: [request.client, request.budget.isEmpty ? nil : request.budget].compactMap { $0 }.joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if !request.items.isEmpty {
                        Text(verbatim: itemsLine)
                            .font(.caption)
                            .lineLimit(2)
                    }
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
