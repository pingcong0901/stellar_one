import SwiftUI

struct LoginView: View {
    @Environment(AppState.self) private var app
    @State private var email = ""
    @State private var password = ""
    @State private var role: Role = .customer
    @FocusState private var focused: Field?

    private enum Field { case email, password }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                BrandMark(size: 64)
                    .padding(.top, 48)

                VStack(alignment: .leading, spacing: 8) {
                    Text("login.title")
                        .font(.largeTitle.weight(.bold))
                    Text("login.subtitle")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }

                VStack(spacing: 12) {
                    TextField("login.email", text: $email)
                        .textContentType(.username)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.next)
                        .focused($focused, equals: .email)
                        .onSubmit { focused = .password }
                        .capsuleField()
                    SecureField("login.password", text: $password)
                        .textContentType(.password)
                        .submitLabel(.go)
                        .focused($focused, equals: .password)
                        .onSubmit(signIn)
                        .capsuleField()
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("login.role")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Picker("login.role", selection: $role) {
                        ForEach(Role.allCases) { role in
                            Text(key: role.titleKey).tag(role)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text("login.demo_hint")
                        .font(.footnote)
                        .foregroundStyle(.tertiary)
                }

                Button(action: signIn) {
                    Text("login.signin")
                }
                .buttonStyle(.primaryCapsule)
                .sensoryFeedback(.success, trigger: app.role)

                Text("app.tagline")
                    .font(.footnote)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .pageBackground()
    }

    private func signIn() {
        focused = nil
        app.signIn(as: role)
    }
}

private extension View {
    func capsuleField() -> some View {
        padding(.horizontal, 22)
            .frame(height: 54)
            .background(Capsule().fill(Palette.surface))
    }
}
