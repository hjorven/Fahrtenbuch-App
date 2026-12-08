import SwiftUI

/// Eigenes Passwort festlegen bzw. ändern. Erscheint nach dem Start von selbst, solange das
/// Konto noch das Start-Passwort hat (Server-Feld users.passwort_aendern).
struct PasswortView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var alt = ""
    @State private var neu = ""
    @State private var wieder = ""
    @State private var fehler: String?
    @State private var laeuft = false
    private var noetig: Bool { Konto.shared.passwortAendern }

    var body: some View {
        NavigationStack {
            Form {
                if noetig {
                    Section {
                        Text("You are still using the initial password everyone received. Please set your own now.")
                            .font(.body)
                    }
                }
                Section {
                    // Benutzername unsichtbar mitgeben, damit die Passwörter-App weiß, zu welchem Konto das neue Passwort gehört.
                    TextField("Email", text: .constant(Konto.shared.anmeldung?.email ?? ""))
                        .textContentType(.username)
                        .disabled(true)
                        .foregroundStyle(.secondary)
                    SecureField("Current password", text: $alt)
                        .textContentType(.password)
                    SecureField("New password (min. 8 characters)", text: $neu)
                        .textContentType(.newPassword)
                    SecureField("Repeat new password", text: $wieder)
                        .textContentType(.newPassword)
                } footer: {
                    Text("Forgot your current password? The admin can reset it on the server.")
                }
                if let fehler {
                    Section { Text(fehler).foregroundStyle(.red).font(.body) }
                }
                Section {
                    Button {
                        Task { await speichern() }
                    } label: {
                        HStack {
                            Text("Save").font(.headline)
                            if laeuft { Spacer(); ProgressView() }
                        }
                        .frame(minHeight: 44)
                    }
                    .disabled(laeuft || alt.isEmpty || neu.isEmpty || wieder.isEmpty)
                }
            }
            .navigationTitle(noetig ? "Your own password" : "Change password")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Later") { dismiss() }.disabled(laeuft)
                }
            }
        }
        .interactiveDismissDisabled(laeuft)
    }

    private func speichern() async {
        fehler = nil
        guard let a = Konto.shared.anmeldung else { fehler = String(localized: "Not connected to the server."); return }
        if neu.count < 8 { fehler = String(localized: "The new password needs at least 8 characters."); return }
        if neu != wieder { fehler = String(localized: "The two new passwords do not match."); return }
        if neu == alt { fehler = String(localized: "The new password must be different from the current one."); return }
        laeuft = true
        defer { laeuft = false }
        guard let url = await PocketBase.ersteErreichbare([a.serverUrl, Konto.shared.tailscaleUrl]) else {
            fehler = String(localized: "No connection to the home server. Please try again on your home Wi-Fi.")
            return
        }
        do {
            try await PocketBase.passwortAendern(server: url, token: a.token, userId: a.userId, alt: alt, neu: neu)
            // Das alte Token gilt nach der Änderung nicht mehr: gleich mit dem neuen Passwort anmelden.
            let r = try await PocketBase.login(server: url, email: a.email, passwort: neu)
            var b = a
            b.token = r.token
            Konto.shared.speichern(b)
            Konto.shared.passwortAendern = false
            dismiss()
        } catch let f as PBFehler {
            fehler = f.status == 400 ? String(localized: "The current password is wrong.") : Fehlertext.aus(f, String(localized: "Changing the password"))
        } catch {
            fehler = String(localized: "No connection to the home server. Please try again on your home Wi-Fi.")
        }
    }
}
