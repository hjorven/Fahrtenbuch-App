import CoreLocation
import SwiftData
import SwiftUI
import UIKit

struct EinstellungenView: View {
    @Query(sort: \Fahrzeug.name) private var fahrzeuge: [Fahrzeug]
    @State private var konto = Konto.shared
    @State private var sync = SyncManager.shared
    @State private var recorder = FahrtRecorder.shared
    @State private var bearbeiten: Fahrzeug?
    @AppStorage("einrichtungFertig") private var einrichtungFertig = true
    @State private var adressenZeigen = false
    @State private var hauptEingabe = ""
    @State private var tailscaleEingabe = ""
    @State private var testLoeschenFragen = false
    @State private var testMeldung: String?
    @State private var passwortZeigen = false
    @State private var abmeldenFragen = false
    @State private var einladungText: String?
    @State private var einladungZeigen = false
    @State private var pruefung: [(name: String, ok: Bool?, text: String)] = []
    @State private var prueftGerade = false
    @State private var problemZeigen = false
    @State private var problemText = ""
    @State private var problemMeldung: String?
    @State private var offeneEintraege = 0
    @Environment(\.modelContext) private var context

    var body: some View {
        Form {
            if let a = konto.anmeldung {
                Section("Account") {
                    LabeledContent("Signed in as", value: a.name.isEmpty ? a.email : a.name)
                    Button {
                        hauptEingabe = a.serverUrl
                        tailscaleEingabe = konto.tailscaleUrl
                        adressenZeigen = true
                    } label: {
                        LabeledContent("Server addresses", value: adressenText(a))
                    }
                    // Roadmap Nr. 1/2: QR mit Adressen und Einladungscode (24 h, einmal benutzbar)
                    Button("Invite family member") {
                        einladungText = nil
                        einladungZeigen = true
                        Task { einladungText = await einladungErstellen() ?? "" }
                    }
                    Button("Report a problem") { problemText = ""; problemZeigen = true }
                    if let problemMeldung { Text(problemMeldung).font(.footnote).foregroundStyle(.secondary) }
                    Button("Change password") { passwortZeigen = true }
                    Button("Sign out", role: .destructive) {
                        // Vorher fragen und nennen, was noch nicht auf dem Server ist (Nachtplan 5b Fall 20).
                        let fahrten = (try? context.fetchCount(FetchDescriptor<Fahrt>(predicate: #Predicate { $0.dirty }))) ?? 0
                        let tank = (try? context.fetchCount(FetchDescriptor<Tankvorgang>(predicate: #Predicate { $0.dirty }))) ?? 0
                        offeneEintraege = fahrten + tank
                        abmeldenFragen = true
                    }
                }
                if konto.anmeldung != nil { PlanungAbschnitte() }
                // Verbindungstest (Roadmap Nr. 5): Ampel mit Hinweis, was zu tun ist.
                Section("Connection test") {
                    Button(prueftGerade ? "Checking ..." : "Test connection") {
                        prueftGerade = true
                        Task { pruefung = await verbindungPruefen(); prueftGerade = false }
                    }
                    .disabled(prueftGerade)
                    ForEach(Array(pruefung.enumerated()), id: \.offset) { _, p in
                        HStack(alignment: .top) {
                            Circle().fill(p.ok == true ? Color.green : p.ok == false ? Color.red : Color.gray).frame(width: 10, height: 10).padding(.top, 5)
                            Text("\(p.name): \(p.text)").font(.subheadline)
                        }
                    }
                }
                Section("Sync") {
                    Button {
                        Task { await sync.sync() }
                    } label: {
                        LabeledContent("Sync now", value: syncText)
                    }
                    if offenZaehlen > 0 {
                        Text(offenZaehlen == 1 ? "1 entry not uploaded yet" : "\(offenZaehlen) entries not uploaded yet")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                }
            } else {
                Section {
                    TextField("Your name", text: $konto.lokalerName)
                    NavigationLink {
                        LoginView()
                    } label: {
                        Label("Connect to server", systemImage: "icloud.and.arrow.up")
                    }
                } header: {
                    Text("Only on this iPhone")
                } footer: {
                    Text("Without a server all trips stay on this device. After connecting they are assigned to your account and shared with the family.")
                }
            }

            Section {
                Stepper("After \(konto.autoStopMinuten) min standstill", value: $konto.autoStopMinuten, in: 3...30)
                Toggle("Record provisionally from shortcut", isOn: $konto.autoVorlaeufig)
            } header: {
                Text("Automatic trip end")
            } footer: {
                Text("Applies from the next trip. The trip end is set to when the standstill began. Record provisionally: the Bluetooth automation (“Ask: Are you driving?”) immediately starts a provisional trip; it only counts after “I'm driving”, “No” deletes it.")
            }

            Section("Vehicles") {
                ForEach(fahrzeuge) { fz in
                    Button {
                        bearbeiten = fz
                    } label: {
                        HStack {
                            Image(systemName: "car.fill").foregroundStyle(Color(hex: fz.farbe))
                            VStack(alignment: .leading) {
                                Text(fz.name).foregroundStyle(.primary)
                                Text(F.kmStand(fz.kmStand) + (fz.preisProKm > 0 ? String(localized: " · \(F.zahl(fz.preisProKm, 2)) €/km fixed") : ""))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            Section {
                Toggle("Test mode", isOn: $konto.testModus)
                if konto.testModus {
                    Picker("Recording rate", selection: $konto.testAufnahmeMeter) {
                        Text("Normal").tag(0)
                        ForEach([10, 25, 50, 100], id: \.self) { Text("\($0) m").tag($0) }
                    }
                }
                Button("Delete all test trips", role: .destructive) { testLoeschenFragen = true }
                if let testMeldung { Text(testMeldung).font(.caption).foregroundStyle(.secondary) }
            } header: {
                Text("Test mode")
            } footer: {
                Text("New trips and fill-ups are marked as tests: they do not count in statistics, odometer or display and get a diagnostics log (battery, GPS, background, sync). The recording rate only keeps route points at the set distance.")
            }

            Section {
                Button("Permissions") { einrichtungFertig = false }
                LabeledContent(String(localized: "Location"), value: standortText)
                if recorder.berechtigung != .authorizedAlways {
                    Button("Allow location \"Always\"") { recorder.immerErfragen() }
                }
                Button("Open iOS Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
            } header: {
                Text("Background")
            } footer: {
                Text("With \"Always\" the widget, Control Center and Shortcuts can start a trip without opening the app. To start via Bluetooth: Shortcuts > Automation > Bluetooth > choose car > “Run Immediately” > action “Ask: Are you driving?” (asks first, never starts silently) or “Start trip”.")
            }

            Section("Help") {
                ForEach(Fehlertext.hilfe, id: \.0) { frage, antwort in
                    DisclosureGroup(frage) { Text(antwort).font(.callout).foregroundStyle(.secondary) }
                }
            }

            Section {
                LabeledContent("Installed", value: String(localized: "Version \(UpdatePruefer.installierteVersion)"))
                Button("Check for updates") { Task { await UpdatePruefer.shared.pruefen(erzwingen: true) } }
                if let neu = UpdatePruefer.shared.neu {
                    Button("New version \(neu.version): open SideStore") { UpdatePruefer.shared.sideStoreOeffnen() }
                } else if let m = UpdatePruefer.shared.meldung {
                    Text(m).foregroundStyle(.secondary)
                }
            } header: {
                Text("App")
            } footer: {
                Text("Updates come via SideStore. LocalDevVPN must be turned on for this. All trips are kept when updating.")
            }
        }
        .alert("Report a problem", isPresented: $problemZeigen) {
            TextField("What happened?", text: $problemText)
            Button("Send") { Task { problemMeldung = await problemSenden(problemText) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The admin will see the report along with the app version and device.")
        }
        .sheet(isPresented: $einladungZeigen) {
            VStack(spacing: 14) {
                Text("Invite family member").font(.title2.bold())
                if let t = einladungText {
                    if t.isEmpty {
                        Text("Invitation failed. Are you connected to the home server?")
                    } else {
                        QrBild(text: t)
                        let c = Verbinden.lesen(t)?.einladung ?? ""
                        Text("In the login screen tap “Scan QR code” or type in the code:").font(.footnote)
                        Text(stride(from: 0, to: c.count, by: 4).map { i in
                            String(c[c.index(c.startIndex, offsetBy: i)..<c.index(c.startIndex, offsetBy: min(i + 4, c.count))])
                        }.joined(separator: "-")).font(.title.monospaced())
                        Text("Valid for 24 hours and only once.").font(.footnote).foregroundStyle(.secondary)
                    }
                } else {
                    ProgressView()
                }
                Button("Done") { einladungZeigen = false }.buttonStyle(.borderedProminent)
            }
            .padding()
            .presentationDetents([.medium, .large])
        }
        .confirmationDialog("Sign out?", isPresented: $abmeldenFragen, titleVisibility: .visible) {
            if offeneEintraege > 0 {
                Button("Sync first") { Task { await sync.sync() } }
                Button("Sign out anyway", role: .destructive) { konto.abmelden() }
            } else {
                Button("Sign out", role: .destructive) { konto.abmelden() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(offeneEintraege > 0
                 ? (offeneEintraege == 1 ? "1 entry is not on the server yet. It stays on the iPhone and will be uploaded after the next sign-in." : "\(offeneEintraege) entries are not on the server yet. They stay on the iPhone and will be uploaded after the next sign-in.")
                 : "Everything is on the server. To sign in again you will need your email and password.")
        }
        .confirmationDialog("Delete all test trips?", isPresented: $testLoeschenFragen, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { testLoeschen() }
        } message: {
            Text("Your test trips and test fill-ups will be deleted. Normal entries are kept.")
        }
        .navigationTitle("Settings")
        .sheet(isPresented: $passwortZeigen) { PasswortView() }
        .sheet(item: $bearbeiten) { fz in
            FahrzeugBearbeiten(fahrzeug: fz)
        }
        .alert("Server addresses", isPresented: $adressenZeigen) {
            TextField("Home network, e.g. http://fahrtenbuch.local:8090", text: $hauptEingabe)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("Tailscale (optional)", text: $tailscaleEingabe)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                let h = Konto.normalisieren(hauptEingabe)
                if !h.isEmpty { konto.serverUrlAendern(h) }
                konto.tailscaleUrl = Konto.normalisieren(tailscaleEingabe)
                Task { await sync.sync() }
            }
        } message: {
            Text("The home network address is tried first, then Tailscale.")
        }
    }

    /// Eigene Test-Einträge weich löschen (geloescht), damit kein Gerät sie wieder hochlädt.
    private func testLoeschen() {
        let ich = konto.userId
        let fahrten = (try? context.fetch(FetchDescriptor<Fahrt>(predicate: #Predicate {
            $0.test && !$0.geloescht && $0.ende != nil && $0.fahrerId == ich
        }))) ?? []
        let tank = (try? context.fetch(FetchDescriptor<Tankvorgang>(predicate: #Predicate {
            $0.test && !$0.geloescht && $0.fahrerId == ich
        }))) ?? []
        for f in fahrten { f.geloescht = true; f.dirty = true }
        for t in tank { t.geloescht = true; t.dirty = true }
        try? context.save()
        let n = fahrten.count + tank.count
        testMeldung = n == 0 ? String(localized: "No test entries found") : String(localized: "\(n) test entries deleted")
        Task { await sync.sync() }
    }

    private func adressenText(_ a: Anmeldung) -> String {
        guard let aktiv = sync.aktiveAdresse else {
            return sync.status == .offline ? String(localized: "unreachable") : a.serverUrl
        }
        if aktiv == Konto.normalisieren(a.serverUrl) { return String(localized: "Home network") }
        if aktiv == Konto.normalisieren(konto.tailscaleUrl) { return "Tailscale" }
        return aktiv
    }

    /// Noch nicht hochgeladene Fahrten und Tankungen (Nachtplan 5c: sichtbar, was fehlt).
    private var offenZaehlen: Int {
        _ = sync.status  // bei jedem Sync neu zählen
        let f = (try? context.fetchCount(FetchDescriptor<Fahrt>(predicate: #Predicate { $0.dirty }))) ?? 0
        let t = (try? context.fetchCount(FetchDescriptor<Tankvorgang>(predicate: #Predicate { $0.dirty }))) ?? 0
        return f + t
    }

    private func problemSenden(_ text: String) async -> String {
        guard !text.isEmpty, let a = konto.anmeldung,
              let url = await PocketBase.ersteErreichbare([a.serverUrl, konto.tailscaleUrl]) else { return String(localized: "Sending failed.") }
        do {
            try await PocketBase.bericht(server: url, token: a.token, userId: a.userId, text: text,
                                         version: UpdatePruefer.installierteVersion,
                                         geraet: "\(UIDevice.current.model), iOS \(UIDevice.current.systemVersion)")
            return String(localized: "Sent, thank you!")
        } catch {
            return String(localized: "Sending failed.")
        }
    }

    private func einladungErstellen() async -> String? {
        guard let a = konto.anmeldung,
              let url = await PocketBase.ersteErreichbare([a.serverUrl, konto.tailscaleUrl]),
              let code = try? await PocketBase.einladung(server: url, token: a.token) else { return nil }
        let dl = URL(string: a.serverUrl).flatMap { $0.host }.map { "http://\($0):8091" } ?? ""
        return Verbinden.bauen(.init(heim: a.serverUrl, tail: konto.tailscaleUrl, dl: dl, einladung: code))
    }

    private func verbindungPruefen() async -> [(name: String, ok: Bool?, text: String)] {
        var aus: [(name: String, ok: Bool?, text: String)] = []
        let heim = Konto.normalisieren(konto.anmeldung?.serverUrl ?? konto.letzteServerUrl)
        if heim.isEmpty {
            aus.append((String(localized: "Home network"), nil, String(localized: "no address. Enter one under Server addresses.")))
        } else {
            let ok = await PocketBase.erreichbar(heim)
            aus.append((String(localized: "Home network"), ok, ok ? heim : String(localized: "\(heim) is not responding. On your home Wi-Fi? Is the Pi on?")))
        }
        let ts = Konto.normalisieren(konto.tailscaleUrl)
        if ts.isEmpty {
            aus.append(("Tailscale", nil, String(localized: "not set. Install the Tailscale app for use on the go.")))
        } else {
            let ok = await PocketBase.erreichbar(ts)
            aus.append(("Tailscale", ok, ok ? ts : String(localized: "\(ts) is not responding. Open the Tailscale app and connect.")))
        }
        let host = URL(string: heim)?.host ?? "fahrtenbuch.local"
        var dlOk = false
        if let u = URL(string: "http://\(host):8091/apps.json"), let (_, r) = try? await URLSession.shared.data(from: u) {
            dlOk = (r as? HTTPURLResponse)?.statusCode == 200
        }
        aus.append((String(localized: "SideStore source"), dlOk, dlOk ? "http://\(host):8091/apps.json" : String(localized: "Port 8091 is not responding, so updates will not work.")))
        let standort = CLLocationManager().authorizationStatus
        aus.append((String(localized: "Location"), standort == .authorizedAlways,
                    standort == .authorizedAlways ? String(localized: "always allowed") : String(localized: "Settings → Fahrtenbuch → Location → “Always”.")))
        return aus
    }

    private var syncText: String {
        switch sync.status {
        case .laeuft: return String(localized: "running ...")
        case .fehler(let t): return t
        case .abgelaufen: return String(localized: "Signed out. Tap the red notice at the top to sign in again.")
        case .offline: return String(localized: "Server unreachable")
        case .bereit:
            guard let d = konto.letzterSync else { return String(localized: "never") }
            return "\(F.datum(d)), \(F.uhrzeit(d))"
        }
    }

    private var standortText: String {
        switch recorder.berechtigung {
        case .authorizedAlways: return String(localized: "Always")
        case .authorizedWhenInUse: return String(localized: "While using")
        case .denied, .restricted: return String(localized: "Denied")
        default: return String(localized: "Not asked")
        }
    }
}

struct FahrzeugBearbeiten: View {
    @Bindable var fahrzeug: Fahrzeug
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var km = ""
    @State private var preis = ""
    @State private var antrieb = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Drive type") {
                    Picker("Drive type", selection: $antrieb) {
                        ForEach(Antrieb.arten, id: \.wert) { Text($0.text).tag($0.wert) }
                    }
                    .pickerStyle(.segmented)
                }
                Section("Odometer") {
                    TextField("Odometer", text: $km).keyboardType(.numberPad)
                }
                Section {
                    TextField("Fixed price per km (optional)", text: $preis).keyboardType(.decimalPad)
                } footer: {
                    Text(antrieb == "elektro" ? "Leave empty to calculate the price from the charging data."
                                              : "Leave empty to calculate the price from the fuel data.")
                }
            }
            .navigationTitle(fahrzeug.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        fahrzeug.kmStand = F.zahl(aus: km.replacingOccurrences(of: ".", with: "")) ?? fahrzeug.kmStand
                        fahrzeug.preisProKm = F.zahl(aus: preis) ?? 0
                        fahrzeug.kraftstoff = antrieb
                        fahrzeug.dirty = true
                        try? context.save()
                        Task { await SyncManager.shared.sync() }
                        dismiss()
                    }
                }
            }
            .onAppear {
                km = F.zahl(fahrzeug.kmStand, 0)
                preis = fahrzeug.preisProKm > 0 ? F.zahl(fahrzeug.preisProKm, 2) : ""
                antrieb = fahrzeug.kraftstoff
            }
        }
        .presentationDetents([.medium, .large])
    }
}
