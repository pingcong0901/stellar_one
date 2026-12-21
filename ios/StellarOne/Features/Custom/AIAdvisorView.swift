import SwiftUI

/// Entry card on the Custom page.
struct AIAdvisorEntry: View {
    var body: some View {
        NavigationLink {
            AIAdvisorView()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "sparkles")
                    .font(.title3)
                    .foregroundStyle(Palette.inkContrast)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Palette.ink))
                VStack(alignment: .leading, spacing: 3) {
                    Text("ai.entry_title").font(.subheadline.weight(.semibold))
                    Text("ai.entry_desc").font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .fill(Palette.surface)
            )
            .contentShape(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// Chat with the AI advisor; once it has a brief, one tap fills the request form.
struct AIAdvisorView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    @State private var turns = [AIAdvisor.Turn(speaker: .assistant, text: L("ai.greeting"))]
    @State private var brief: AIBrief?
    @State private var ready = false
    @State private var input = ""
    @State private var loading = false
    @State private var errorKey: String?
    @State private var consultationId: String?
    @FocusState private var focused: Bool

    private let starters = ["ai.starter1", "ai.starter2", "ai.starter3"]

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    // Third-party AI notice, always visible at the top of the conversation.
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "info.circle")
                        Text("ai.disclaimer")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Palette.surface))

                    ForEach(turns) { turn in
                        Bubble(turn: turn)
                    }

                    if turns.count == 1 {
                        VStack(alignment: .trailing, spacing: 8) {
                            ForEach(starters, id: \.self) { key in
                                Button { send(L(key)) } label: { Text(key: key) }
                                    .buttonStyle(.secondaryCapsuleCompact)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }

                    if loading {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("ai.thinking").font(.footnote).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .transition(.opacity)
                    }

                    if let errorKey {
                        Label { Text(key: errorKey) } icon: { Image(systemName: "exclamationmark.circle") }
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if ready, let brief {
                        BriefCard(brief: brief) {
                            app.customDraft = brief
                            app.customDraftConsultation = consultationId
                            dismiss()
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

                    Color.clear.frame(height: 1).id("bottom")
                }
                .padding(Metrics.screenPadding)
                .animation(.snappy, value: turns)
                .animation(.snappy, value: loading)
                .animation(.snappy, value: ready)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: turns) { scrollDown(proxy) }
            .onChange(of: loading) { scrollDown(proxy) }
            .onChange(of: ready) { scrollDown(proxy) }
        }
        .pageBackground()
        .safeAreaInset(edge: .bottom) { inputBar }
        .navigationTitle(Text("ai.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: restart) { Image(systemName: "arrow.counterclockwise") }
                    .accessibilityLabel(Text("ai.restart"))
                    .disabled(turns.count == 1 || loading)
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: turns.count)
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("ai.placeholder", text: $input, axis: .vertical)
                .lineLimit(1...5)
                .focused($focused)
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Palette.surface))
            Button { send(input) } label: {
                Image(systemName: "arrow.up")
            }
            .buttonStyle(.circleIcon(size: 46, filled: true))
            .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || loading)
            .accessibilityLabel(Text("ai.send"))
        }
        .padding(.horizontal, Metrics.screenPadding)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func scrollDown(_ proxy: ScrollViewProxy) {
        withAnimation(.snappy) { proxy.scrollTo("bottom", anchor: .bottom) }
    }

    private func send(_ raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !loading else { return }
        turns.append(.init(speaker: .user, text: text))
        input = ""
        errorKey = nil
        loading = true
        Task {
            do {
                let reply = try await AIAdvisor.send(api: app.api, turns, consultationId: consultationId)
                consultationId = reply.consultationId ?? consultationId
                turns.append(.init(speaker: .assistant, text: reply.reply))
                brief = reply.brief
                ready = reply.ready
            } catch {
                // Put the message back so it can be resent.
                if turns.last?.speaker == .user { turns.removeLast() }
                input = text
                errorKey = (error as? AIAdvisor.Failure)?.messageKey ?? "ai.error"
            }
            loading = false
        }
    }

    private func restart() {
        turns = [AIAdvisor.Turn(speaker: .assistant, text: L("ai.greeting"))]
        consultationId = nil
        brief = nil
        ready = false
        errorKey = nil
        input = ""
    }
}

private struct Bubble: View {
    let turn: AIAdvisor.Turn
    private var mine: Bool { turn.speaker == .user }

    var body: some View {
        Text(verbatim: turn.text)
            .font(.body)
            .foregroundStyle(mine ? Palette.inkContrast : Palette.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(mine ? Palette.ink : Palette.surface)
            )
            .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
            .padding(mine ? .leading : .trailing, 48)
            .textSelection(.enabled)
    }
}

private struct BriefCard: View {
    let brief: AIBrief
    let apply: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label { Text("ai.brief") } icon: { Image(systemName: "sparkles") }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            Text(verbatim: brief.title).font(.headline)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    tag(L(brief.serviceType.titleKey))
                    tag(brief.budget)
                    tag(L(brief.timelineValue.titleKey))
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                ForEach(brief.features, id: \.self) { feature in
                    HStack(spacing: 10) {
                        Image(systemName: feature.isMust ? "checkmark.circle.fill" : "circle.dashed")
                            .foregroundStyle(feature.isMust ? Palette.ink : .secondary)
                        Text(verbatim: feature.name).font(.subheadline)
                        Spacer(minLength: 8)
                        Text(key: feature.isMust ? "ai.must" : "ai.nice")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Text(verbatim: brief.summary)
                .font(.footnote)
                .foregroundStyle(.secondary)

            Button(action: apply) {
                Label { Text("ai.apply") } icon: { Image(systemName: "square.and.pencil") }
            }
            .buttonStyle(.primaryCapsule)

            Text("ai.disclaimer")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity)
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                .fill(Palette.surface)
        )
    }

    private func tag(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(Palette.control))
    }
}
