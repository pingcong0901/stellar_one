import SwiftUI

/// Email / password sign-in and sign-up through Supabase Auth. The role is assigned on the
/// server (so_profiles.role); there is no role picker.
struct LoginView: View {
    @Environment(AppState.self) private var app
    @State private var signUp = false
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var busy = false
    @State private var messageKey: String?
    @State private var isError = false
    @FocusState private var focused: Field?

    private enum Field { case name, email, password }

    private var emailValid: Bool {
        let value = email.trimmingCharacters(in: .whitespaces)
        return value.contains("@") && value.contains(".") && !value.contains(" ")
    }

    private var canSubmit: Bool {
        !busy && emailValid && password.count >= (signUp ? 8 : 1) && (!signUp || !name.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                BrandMark(size: 64)
                    .padding(.top, 48)

                Text("login.title")
                    .font(.largeTitle.weight(.bold))

                VStack(alignment: .leading, spacing: 12) {
                    if signUp {
                        TextField("login.name", text: $name)
                            .textContentType(.name)
                            .submitLabel(.next)
                            .focused($focused, equals: .name)
                            .onSubmit { focused = .email }
                            .capsuleField()
                    }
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
                        .textContentType(signUp ? .newPassword : .password)
                        .submitLabel(.go)
                        .focused($focused, equals: .password)
                        .onSubmit(submit)
                        .capsuleField()
                    if signUp {
                        Text("password.rule")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 16)
                    }
                    if let messageKey {
                        Text(key: messageKey)
                            .font(.footnote)
                            .foregroundStyle(isError ? Color.red : Color.secondary)
                            .padding(.horizontal, 16)
                    }
                }

                VStack(spacing: 8) {
                    Button(action: submit) {
                        Text(LocalizedStringKey(signUp ? "login.signup" : "login.signin"))
                    }
                    .buttonStyle(.primaryCapsule)
                    .disabled(!canSubmit)
                    .sensoryFeedback(.success, trigger: app.role)

                    Button(LocalizedStringKey(signUp ? "login.have_account" : "login.no_account")) {
                        signUp.toggle()
                        messageKey = nil
                    }
                    .font(.subheadline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)

                    if !signUp {
                        Button("login.forgot", action: recover)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                .tint(.primary)

                VStack(spacing: 6) {
                    Text("login.agree")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    HStack(spacing: 16) {
                        Link("me.terms", destination: AppConfig.termsURL)
                        Link("me.privacy", destination: AppConfig.privacyURL)
                    }
                    .font(.footnote.weight(.semibold))
                    .tint(.primary)
                }
                .frame(maxWidth: .infinity)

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

    private func submit() {
        guard canSubmit else { return }
        focused = nil
        busy = true
        messageKey = nil
        Task {
            let result = signUp
                ? await app.signUp(name: name, email: email, password: password)
                : await app.signIn(email: email, password: password)
            busy = false
            switch result {
            case .signedIn:
                break
            case .confirmEmail:
                isError = false
                messageKey = "login.check_email"
                signUp = false
                password = ""
            case .failed(let code):
                isError = true
                messageKey = Self.messageKey(for: code)
            }
        }
    }

    private func recover() {
        guard emailValid else {
            isError = true
            messageKey = "login.email"
            return
        }
        Task {
            let ok = await app.recoverPassword(email: email)
            isError = !ok
            messageKey = ok ? "login.reset_sent" : "common.network"
        }
    }

    private static func messageKey(for code: String?) -> String {
        switch code {
        case "invalid_credentials", "invalid_grant": "login.invalid"
        case "email_not_confirmed": "login.unconfirmed"
        case "user_already_exists", "email_exists": "login.exists"
        case "weak_password": "password.rule"
        case "network": "common.network"
        default: "common.error"
        }
    }
}

private extension View {
    func capsuleField() -> some View {
        padding(.horizontal, 22)
            .frame(height: 54)
            .background(Capsule().fill(Palette.surface))
    }
}
