import SwiftUI
import PhotosUI
import UIKit

/// Edit avatar, name, email, phone; entry to change password.
struct ProfileView: View {
    @Environment(AppState.self) private var app
    @State private var draft = UserProfile(name: "", email: "", phone: "")
    @State private var photo: PhotosPickerItem?
    @State private var saved = false
    @State private var saving = false
    @State private var messageKey: String?

    private var hasChanges: Bool { draft != app.profile }
    private var isValid: Bool {
        !draft.name.trimmingCharacters(in: .whitespaces).isEmpty && draft.email.contains("@")
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: 14) {
                    Avatar(name: draft.name, image: app.avatar, size: 104)
                    PhotosPicker(selection: $photo, matching: .images) {
                        Label(LocalizedStringKey("profile.change_avatar"), systemImage: "camera")
                    }
                    .buttonStyle(.secondaryCapsuleCompact)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .listRowBackground(Color.clear)

            Section {
                field("profile.name", text: $draft.name, content: .name, keyboard: .default)
                field("profile.email", text: $draft.email, content: .emailAddress, keyboard: .emailAddress)
                field("profile.phone", text: $draft.phone, content: .telephoneNumber, keyboard: .phonePad)
            }
            .listRowBackground(Palette.surface)

            Section {
                NavigationLink {
                    ChangePasswordView()
                } label: {
                    Label(LocalizedStringKey("profile.change_password"), systemImage: "lock")
                }
            }
            .listRowBackground(Palette.surface)
        }
        .monochromeList()
        .navigationTitle(Text("profile.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button {
                    saving = true
                    Task {
                        let result = await app.saveProfile(UserProfile(
                            name: draft.name.trimmingCharacters(in: .whitespaces),
                            email: draft.email.trimmingCharacters(in: .whitespaces),
                            phone: draft.phone.trimmingCharacters(in: .whitespaces)
                        ))
                        saving = false
                        switch result {
                        case .saved: saved.toggle()
                        case .emailConfirmationSent: messageKey = "profile.email_confirm"
                        case .failed: messageKey = "common.error"
                        }
                        draft = app.profile
                    }
                } label: {
                    Text("common.save").bold()
                }
                .disabled(!hasChanges || !isValid || saving)
            }
        }
        .sensoryFeedback(.success, trigger: saved)
        .alert(
            Text(verbatim: messageKey.map { L($0) } ?? ""),
            isPresented: Binding(get: { messageKey != nil }, set: { if !$0 { messageKey = nil } })
        ) {
            Button { messageKey = nil } label: { Text("common.done") }
        }
        .onAppear { draft = app.profile }
        .onChange(of: photo) {
            guard let photo else { return }
            Task {
                if let data = try? await photo.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    app.setAvatar(image.squareThumbnail(side: 512))
                }
            }
        }
    }

    private func field(_ titleKey: String, text: Binding<String>, content: UITextContentType, keyboard: UIKeyboardType) -> some View {
        HStack {
            Text(key: titleKey)
                .foregroundStyle(.secondary)
                .frame(width: 90, alignment: .leading)
            TextField(LocalizedStringKey(titleKey), text: text)
                .textContentType(content)
                .keyboardType(keyboard)
                .textInputAutocapitalization(keyboard == .default ? .words : .never)
                .autocorrectionDisabled()
                .multilineTextAlignment(.trailing)
        }
    }
}

struct ChangePasswordView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var current = ""
    @State private var new = ""
    @State private var confirm = ""
    @State private var error: AppState.PasswordError?
    @State private var done = false
    @State private var busy = false

    var body: some View {
        List {
            Section {
                SecureField("password.current", text: $current)
                    .textContentType(.password)
                SecureField("password.new", text: $new)
                    .textContentType(.newPassword)
                SecureField("password.confirm", text: $confirm)
                    .textContentType(.newPassword)
            } footer: {
                Text(key: {
                    switch error {
                    case .mismatch: "password.mismatch"
                    case .wrongCurrent: "password.wrong_current"
                    case .failed: "common.error"
                    default: "password.rule"
                    }
                }())
                    .foregroundStyle(error == nil ? Color.secondary : Color.red)
            }
            .listRowBackground(Palette.surface)

            Section {
                Button {
                    busy = true
                    Task {
                        error = await app.changePassword(current: current, new: new, confirm: confirm)
                        busy = false
                        if error == nil { done = true }
                    }
                } label: {
                    Text("common.save")
                }
                .buttonStyle(.primaryCapsule)
                .disabled(busy || current.isEmpty || new.isEmpty || confirm.isEmpty)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
        .monochromeList()
        .navigationTitle(Text("profile.change_password"))
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.error, trigger: error)
        .alert(Text("password.updated"), isPresented: $done) {
            Button { dismiss() } label: { Text("common.done") }
        }
    }
}

private extension UIImage {
    /// Center-cropped square, downscaled for the avatar.
    func squareThumbnail(side: CGFloat) -> UIImage {
        let edge = min(size.width, size.height)
        let origin = CGPoint(x: (size.width - edge) / 2, y: (size.height - edge) / 2)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            let scale = side / edge
            draw(in: CGRect(x: -origin.x * scale, y: -origin.y * scale, width: size.width * scale, height: size.height * scale))
        }
    }
}
