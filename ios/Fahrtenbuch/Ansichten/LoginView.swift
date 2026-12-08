import SwiftUI

struct LoginView: View {
    @State private var server = Konto.shared.letzteServerUrl
    @State private var tailscale = Konto.shared.tailscaleUrl
    @State private var email = Konto.shared.letzteEmail
    @State private var passwort = ""
    @State private var fehler: String?
    @State private var laedt = false
    /// "login", "einladung" (Konto mit Code anlegen) oder "reset" (neues Passwort mit Code vom Admin)
    @State private var modus = "login"
    @State private var code = ""
    @State private var name = ""
    @State private var qrHinweis: String?
    @State private var suche: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
            Form {
                Section {
                    VStack(spacing: 12) {
                        Image(systemName: "car.fill")
                            .font(.system(size: 56))
                            .foregroundStyle(.tint)
                        Text("Fahrtenbuch").font(.largeTitle.bold())
                        Text("Connect to the server on your home network. Trips saved only on this iPhone so far will then be uploaded.")
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .listRowBackground(Color.clear)
                }
                Section {
                    QrScanKnoepfe { text in
                        guard let d = Verbinden.lesen(text) else { qrHinweis = String(localized: "This is not a Fahrtenbuch code."); return }
                        if !d.heim.isEmpty { server = d.heim }
                        if !d.tail.isEmpty { tailscale = d.tail }
                        if !d.einladung.isEmpty { modus = "einladung"; code = d.einladung }
                        if !d.reset.isEmpty { modus = "reset"; code = d.reset }
                        qrHinweis = modus == "einladung" ? String(localized: "Invitation detected. Enter name, email and password.")
                            : modus == "reset" ? String(localized: "Reset code detected. Enter a new password.") : String(localized: "Addresses applied.")
                    }
                    if let qrHinweis { Text(qrHinweis).foregroundStyle(.tint) }
                    // Zweiter Weg ohne Kamera (Nachtplan 5c)
                    Picker("Type", selection: $modus) {
                        Text("Sign in").tag("login")
                        Text("Invitation").tag("einladung")
                        Text("Forgot password").tag("reset")
                    }
                    .pickerStyle(.segmented)
                    if modus != "login" {
                        TextField("Code (12 characters)", text: $code)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                    }
                } header: {
                    Text("QR code or code")
                }
                Section {
                    TextField("Home network, e.g. http://fahrtenbuch.local:8090", text: $server)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Tailscale (optional), e.g. http://100.x.y.z:8090", text: $tailscale)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Search for server on Wi-Fi") {
                        suche = String(localized: "Searching Wi-Fi ...")
                        Task {
                            if let gefunden = await ServerSuche.suchen() {
                                server = gefunden
                                suche = String(localized: "Found: \(gefunden)")
                            } else {
                                suche = String(localized: "No server found. Enter the address manually.")
                            }
                        }
                    }
                    if let suche { Text(suche).font(.footnote).foregroundStyle(.secondary) }
                } header: {
                    Text("Server")
                } footer: {
                    Text("The home network address is tried first, then Tailscale.")
                }
                Section {
                    if modus == "einladung" {
                        TextField("Your name", text: $name)
                    }
                    if modus != "reset" {
                    TextField("Email", text: $email)
                        .keyboardType(.emailAddress)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    }
                    SecureField(modus == "login" ? "Password" : "New password (at least 8 characters)", text: $passwort)
                        .textContentType(modus == "login" ? .password : .newPassword)
                } header: {
                    Text("Login")
                } footer: {
                    Text("Forgot your password? The admin can show you a reset code on the display or in the admin UI. Scan or type it in above.")
                }
                if let fehler {
                    Section { Text(fehler).foregroundStyle(.red) }
                }
                Section {
                    Button {
                        Task { await anmelden() }
                    } label: {
                        HStack {
                            Spacer()
                            if laedt { ProgressView() } else {
                                Text(modus == "einladung" ? "Create account" : modus == "reset" ? "Set password and sign in" : "Sign in").bold()
                            }
                            Spacer()
                        }
                    }
                    .buttonStyle(.glassProminent)
                    .disabled(laedt || server.isEmpty || passwort.isEmpty || (modus != "reset" && email.isEmpty) || (modus == "einladung" && name.isEmpty))
                    .listRowBackground(Color.clear)
                }
            }
            .navigationTitle("Connect server")
            .navigationBarTitleDisplayMode(.inline)
    }

    private func anmelden() async {
        laedt = true
        fehler = nil
        defer { laedt = false }
        let haupt = Konto.normalisieren(server)
        let ts = Konto.normalisieren(tailscale)
        guard let url = await PocketBase.ersteErreichbare([haupt, ts]) else {
            fehler = String(localized: "Server unreachable. Check the addresses, Wi-Fi and Tailscale.")
            return
        }
        if modus != "login" && Verbinden.code(code).isEmpty {
            fehler = String(localized: "The code has 12 characters.")
            return
        }
        do {
            let mail = email.trimmingCharacters(in: .whitespaces)
            let r: PocketBase.Login
            switch modus {
            case "einladung":
                r = try await PocketBase.beitreten(server: url, code: Verbinden.code(code), name: name.trimmingCharacters(in: .whitespaces), email: mail, passwort: passwort)
            case "reset":
                r = try await PocketBase.zuruecksetzen(server: url, code: Verbinden.code(code), passwort: passwort)
            default:
                r = try await PocketBase.login(server: url, email: mail, passwort: passwort)
            }
            Konto.shared.zusammenfuehren = true
            Konto.shared.passwortAendern = r.passwortAendern
            Konto.shared.tailscaleUrl = ts
            Konto.shared.speichern(Anmeldung(serverUrl: haupt.isEmpty ? url : haupt, token: r.token, userId: r.userId, name: r.name,
                                             email: email.trimmingCharacters(in: .whitespaces)))
            await SyncManager.shared.sync()
            dismiss()
        } catch let f as PBFehler {
            fehler = f.status == 400 ? (modus == "login" ? String(localized: "Wrong email or password") : f.text) : Fehlertext.aus(f, String(localized: "Signing in"))
        } catch {
            fehler = String(localized: "Server unreachable. Check the address and Wi-Fi.")
        }
    }
}
