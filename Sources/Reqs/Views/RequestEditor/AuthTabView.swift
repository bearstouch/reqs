import SwiftUI

struct AuthTabView: View {
    @Bindable var request: APIRequest
    /// What `{{variables}}` in the credentials resolve to; nil when the request has no collection.
    var resolver: VariableResolver? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Authentication")
                        .font(.headline)
                    Spacer()
                    Picker("Type", selection: $request.authenticationType) {
                        ForEach(AuthenticationType.allCases) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 120)
                }

                HairlineDivider()

                switch request.authenticationType {
                case .none:
                    noAuthView
                case .bearer:
                    bearerAuthView
                case .basic:
                    basicAuthView
                case .oauth2:
                    oauth2View
                }

                Spacer()
            }
            .padding()
        }
    }

    private var noAuthView: some View {
        VStack(spacing: 12) {
            Image(systemName: "lock.open")
                .font(.largeTitle)
                .foregroundColor(.secondary)
            Text("No Authentication")
                .font(.title3)
            Text("This request does not require authentication.")
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private var bearerAuthView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Bearer Token")
                .font(.subheadline)
                .foregroundColor(.secondary)

            HStack {
                RevealableSecureField(
                    placeholder: "Enter token", noun: "Token",
                    text: Binding(
                        get: { request.authBearerToken ?? "" },
                        set: { request.authBearerToken = $0 }
                    )
                )

                Button(action: {
                    if let token = request.authBearerToken {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(token, forType: .string)
                    }
                }) {
                    Image(systemName: "doc.on.doc")
                }
                .buttonStyle(.bordered)
                .help("Copy to clipboard")
                .accessibilityLabel("Copy Token")
            }

            AuthVariableNoteView(texts: [request.authBearerToken ?? ""], resolver: resolver)

            Text("The token will be sent as: Authorization: Bearer <token>")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    private var basicAuthView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Basic Authentication")
                .font(.subheadline)
                .foregroundColor(.secondary)

            HStack(spacing: 12) {
                VStack(alignment: .leading) {
                    Text("Username")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    TextField(
                        "Username",
                        text: Binding(
                            get: { request.authBasicUsername ?? "" },
                            set: { request.authBasicUsername = $0 }
                        )
                    )
                    .textFieldStyle(.themed)
                }

                VStack(alignment: .leading) {
                    Text("Password")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    RevealableSecureField(
                        placeholder: "Password", noun: "Password",
                        text: Binding(
                            get: { request.authBasicPassword ?? "" },
                            set: { request.authBasicPassword = $0 }
                        )
                    )
                }
            }

            AuthVariableNoteView(texts: [request.authBasicUsername ?? "", request.authBasicPassword ?? ""], resolver: resolver)

            Text("Credentials will be Base64 encoded and sent as: Authorization: Basic <encoded>")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    private var oauth2View: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("OAuth 2.0 Configuration")
                .font(.subheadline)
                .foregroundColor(.secondary)

            Group {
                LabeledTextField(
                    label: "Authorization URL",
                    text: oauthBinding(\.authorizationURL))

                LabeledTextField(
                    label: "Token URL",
                    text: oauthBinding(\.tokenURL))

                LabeledTextField(
                    label: "Client ID",
                    text: oauthBinding(\.clientID))

                LabeledTextField(
                    label: "Client Secret",
                    text: oauthBinding(\.clientSecret), isSecure: true)

                LabeledTextField(
                    label: "Scope",
                    text: oauthBinding(\.scope))

                LabeledTextField(
                    label: "Redirect URI",
                    text: oauthBinding(\.redirectURI))
            }

            Button("Get New Access Token") {
                // OAuth flow would be triggered here
            }
            .buttonStyle(.borderedProminent)
            .padding(.top, 8)
        }
    }

    /// One OAuth field of the request, made on first edit.
    private func oauthBinding(_ field: WritableKeyPath<OAuthConfig, String>) -> Binding<String> {
        Binding(
            get: { request.authOAuthConfig?[keyPath: field] ?? "" },
            set: { request.authOAuthConfig = Self.oauthConfig(request.authOAuthConfig, setting: field, to: $0) }
        )
    }

    /// `config` (or a new, empty one) with `field` set to `value`; the other fields are kept.
    static func oauthConfig(_ config: OAuthConfig?, setting field: WritableKeyPath<OAuthConfig, String>, to value: String) -> OAuthConfig {
        var config = config ?? OAuthConfig()
        config[keyPath: field] = value
        return config
    }
}

struct LabeledTextField: View {
    let label: String
    @Binding var text: String
    var isSecure: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
            if isSecure {
                RevealableSecureField(placeholder: label, noun: label, text: $text)
            } else {
                TextField(label, text: $text)
                    .textFieldStyle(.themed)
            }
        }
    }
}

/// A secure field with a button that shows what was typed, so `{{token}}` can be told from a pasted token.
/// It starts hidden: the editor's `.id(request.id)` gives each request a new one.
struct RevealableSecureField: View {
    let placeholder: String
    /// What the field holds, for the button's label ("Show Token").
    let noun: String
    @Binding var text: String
    @State private var isRevealed = false
    /// Kept across the swap between the secure and plain field, so clicking the eye doesn't end editing.
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Group {
                if isRevealed {
                    TextField(placeholder, text: $text)
                } else {
                    SecureField(placeholder, text: $text)
                }
            }
            .textFieldStyle(.themed)
            .focused($isFocused)

            Button {
                let wasFocused = isFocused
                isRevealed.toggle()
                if wasFocused { Task { isFocused = true } }
            } label: {
                Image(systemName: isRevealed ? "eye.slash" : "eye")
                    .frame(width: 16)
            }
            .buttonStyle(.borderless)
            .help(Self.buttonTitle(isRevealed: isRevealed, noun: noun))
            .accessibilityLabel(Self.buttonTitle(isRevealed: isRevealed, noun: noun))
        }
    }

    static func buttonTitle(isRevealed: Bool, noun: String) -> String { "\(isRevealed ? "Hide" : "Show") \(noun)" }
}

/// The line under the credentials about `{{variables}}`: how to use them, which ones are used and where they come
/// from, or which are not defined (and so are sent as written). Values are never shown: they are credentials.
enum AuthVariableNote {
    struct Note: Equatable {
        let text: String
        let isWarning: Bool
        var symbol: String { isWarning ? "exclamationmark.triangle.fill" : "curlybraces" }
    }

    /// `resolver` is nil when the request has no collection, so no variable can be defined.
    static func note(texts: [String], resolver: VariableResolver?) -> Note {
        var seen: Set<String> = []
        let names = texts.flatMap { VariableResolver.references(in: $0).map(\.1) }.filter { seen.insert($0).inserted }
        guard let resolver else {
            guard !names.isEmpty else { return Note(text: "Variables need a collection: in a request outside one, {{name}} is sent as written.", isWarning: false) }
            return Note(text: "Sent as written, because this request has no collection: " + list(names), isWarning: true)
        }
        guard !names.isEmpty else { return Note(text: "Type {{name}} to use a variable from the collection's environments.", isWarning: false) }
        // What can't be resolved. A secret's value is never described, so a name missing inside one is reported as the secret.
        var problems: [String] = []
        for name in names {
            guard let entry = resolver.entry(name) else {
                problems.append("{{\(name)}}")
                continue
            }
            let nested = resolver.missingVariables(in: entry.value)
            guard !nested.isEmpty else { continue }
            problems += entry.isSecret ? ["a variable inside {{\(name)}}"] : nested.map { "{{\($0)}}" }
        }
        var problemsSeen: Set<String> = []
        problems = problems.filter { problemsSeen.insert($0).inserted }
        if !problems.isEmpty {
            let pronoun = problems.count == 1 ? "it" : "them"
            let reason =
                resolver.selectedName.map { "neither \($0) nor \(resolver.defaultName) defines \(pronoun)" } ?? "\(resolver.defaultName) doesn't define \(pronoun)"
            return Note(text: "Sent as written, because \(reason): " + problems.joined(separator: ", "), isWarning: true)
        }
        let used = names.map { name in
            let source = resolver.entry(name)?.source == .selected ? resolver.selectedName ?? "the selected environment" : resolver.defaultName
            return "{{\(name)}} from \(source)"
        }
        return Note(text: "Uses " + used.joined(separator: ", ") + ".", isWarning: false)
    }

    private static func list(_ names: [String]) -> String { names.map { "{{\($0)}}" }.joined(separator: ", ") }
}

struct AuthVariableNoteView: View {
    let texts: [String]
    let resolver: VariableResolver?

    var body: some View {
        let note = AuthVariableNote.note(texts: texts, resolver: resolver)
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: note.symbol)
                .foregroundStyle(note.isWarning ? Theme.warning : Theme.info)
                .accessibilityHidden(true)
            Text(note.text)
                .foregroundColor(note.isWarning ? .primary : .secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption)
        .accessibilityElement(children: .combine)
    }
}
