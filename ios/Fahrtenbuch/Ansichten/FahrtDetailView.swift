import MapKit
import SwiftData
import SwiftUI

struct FahrtDetailView: View {
    @Bindable var fahrt: Fahrt
    @Query private var fahrzeuge: [Fahrzeug]
    @Query private var benutzer: [Benutzer]
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var loeschenFragen = false
    @State private var zweck = ""
    @State private var notiz = ""
    @State private var gespeichert = false
    @State private var bearbeiten = false
    @State private var tacho = false
    @State private var teilen = false
    @State private var naechste: Fahrt?
    @State private var zusammenFragen = false
    @State private var mitFehler: String?
    @State private var fahrerWaehlen = false

    private var eigene: Bool { fahrt.fahrerId == Konto.shared.userId }

    var body: some View {
        let fz = fahrzeuge.first { $0.id == fahrt.fahrzeugId }
        let punkte = Polyline.decode(fahrt.route)
        let n = namen(benutzer)

        Form {
            if punkte.count >= 2 {
                Section {
                    Map(initialPosition: .automatic, interactionModes: [.zoom, .pan]) {
                        MapPolyline(coordinates: punkte)
                            .stroke(Color(hex: fz?.farbe ?? ""), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                        if let a = punkte.first { Marker("Start", systemImage: "flag", coordinate: a).tint(.green) }
                        if let b = punkte.last { Marker("Destination", systemImage: "flag.checkered", coordinate: b).tint(.red) }
                    }
                    .frame(height: 280)
                    .listRowInsets(EdgeInsets())
                }
            }
            Section {
                LabeledContent("Car", value: fz?.name ?? String(localized: "Car"))
                LabeledContent("Driver", value: n[fahrt.fahrerId] ?? String(localized: "Driver"))
                LabeledContent("Date", value: F.tag(fahrt.start))
                if let ende = fahrt.ende {
                    LabeledContent("Time", value: "\(F.uhrzeit(fahrt.start))–\(F.uhrzeit(ende)) (\(F.dauer(ende.timeIntervalSince(fahrt.start))))")
                } else {
                    LabeledContent("Time", value: String(localized: "running since \(F.uhrzeit(fahrt.start))"))
                }
                LabeledContent("Distance", value: F.km(fahrt.km))
                if abs(fahrt.km - fahrt.streckeKm) > 0.05 && fahrt.streckeKm > 0 {
                    LabeledContent("Measured by GPS", value: F.km(fahrt.streckeKm))
                }
                if !fahrt.startOrt.isEmpty || !fahrt.zielOrt.isEmpty {
                    LabeledContent("From", value: fahrt.startOrt)
                    LabeledContent("To", value: fahrt.zielOrt)
                }
                LabeledContent("Odometer", value: "\(F.kmStand(fahrt.kmStart)) → \(F.kmStand(fahrt.kmEnde))")
                LabeledContent("Average", value: "\(F.zahl(fahrt.schnittKmh, 0)) km/h")
                LabeledContent("Top speed", value: "\(F.zahl(fahrt.maxKmh, 0)) km/h")
            }
            if fahrt.test {
                let diagnose = Diagnose.aus(fahrt.diagnose)
                Section {
                    if let diagnose {
                        ForEach(Array(diagnose.zeilen().enumerated()), id: \.offset) { _, z in
                            LabeledContent(z.0, value: z.1)
                        }
                    } else {
                        Text("No diagnostics saved.")
                    }
                    ShareLink(item: diagnoseText(fz?.name ?? "", diagnose), subject: Text("Fahrtenbuch diagnostics")) {
                        Label("Export diagnostics", systemImage: "square.and.arrow.up")
                    }
                } header: {
                    Text("Test trip")
                } footer: {
                    Text("Not counted in statistics, odometer or display.")
                }
            }
            Section("Purpose") {
                Picker("Purpose", selection: $zweck) {
                    ForEach(F.zwecke, id: \.0) { Text($0.1).tag($0.0) }
                }
                .pickerStyle(.segmented)
                .disabled(!eigene)
            }
            Section("Note") {
                TextField("Note", text: $notiz, axis: .vertical)
                    .disabled(!eigene)
            }
            if eigene && fahrt.ende != nil {
                Section {
                    Button("Enter odometer reading", systemImage: "gauge.with.dots.needle.50percent") { tacho = true }
                    Button("Edit", systemImage: "pencil") { bearbeiten = true }
                    Button("Split", systemImage: "scissors") { teilen = true }
                    Button("Merge with next trip", systemImage: "arrow.triangle.merge") {
                        naechste = naechsteFahrt()
                        zusammenFragen = true
                    }
                }
            }
            // Roadmap Nr. 6: vorläufige Fahrt bestätigen, Mitfahrer, Fahrer ändern.
            if eigene && fahrt.vorlaeufig && fahrt.ende != nil {
                Section {
                    Button("Yes, that was my trip") { fahrt.vorlaeufig = false; fahrt.dirty = true; speichernUndSync() }
                    Button("Someone else drove") { fahrerWaehlen = true }.disabled(!fahrt.aufServer)
                    Button("Delete", role: .destructive) { loeschenFragen = true }
                } header: {
                    Text("Was this your trip?")
                } footer: {
                    Text("Recorded automatically. It only counts once you confirm it.")
                }
            }
            if fahrt.ende != nil && !fahrt.test {
                Section {
                    LabeledContent("Passengers", value: fahrt.mitfahrer.isEmpty ? String(localized: "nobody") : fahrt.mitfahrer.map { n[$0] ?? String(localized: "someone") }.joined(separator: ", "))
                    if !eigene {
                        let dabei = fahrt.mitfahrer.contains(Konto.shared.userId)
                        Button(dabei ? "I wasn't on this trip after all" : "I was a passenger") { Task { await mitfahren(raus: dabei) } }
                    }
                    if let mitFehler { Text(mitFehler).font(.footnote).foregroundStyle(.red) }
                } footer: {
                    if !fahrt.mitfahrer.isEmpty {
                        Text("The cost of this trip is shared by \(1 + fahrt.mitfahrer.count) people; the km count for the driver.")
                    }
                }
            }
            if eigene {
                Section {
                    if fahrt.ende != nil && fahrt.aufServer && !fahrt.test {
                        Button("Change driver") { fahrerWaehlen = true }
                    }
                    Button("Delete trip", role: .destructive) { loeschenFragen = true }
                }
            } else {
                Section {
                    Text("Only \(n[fahrt.fahrerId] ?? String(localized: "the driver")) can edit this trip.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(fz?.name ?? String(localized: "Trip"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if eigene && (zweck != fahrt.zweck || notiz != fahrt.notiz) {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        sichern()
                        withAnimation { gespeichert = true }
                        Task {
                            try? await Task.sleep(for: .seconds(1.5))
                            withAnimation { gespeichert = false }
                        }
                    }
                }
            }
        }
        .onAppear {
            zweck = fahrt.zweck
            notiz = fahrt.notiz
        }
        // Zurück ohne "Sichern" verlor sonst still die Änderungen an Zweck und Notiz.
        .onDisappear {
            if eigene && !fahrt.geloescht && (zweck != fahrt.zweck || notiz.trimmingCharacters(in: .whitespacesAndNewlines) != fahrt.notiz) {
                sichern()
            }
        }
        .overlay(alignment: .bottom) {
            if gespeichert {
                Text("Saved")
                    .font(.subheadline.bold())
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(.thinMaterial, in: Capsule())
                    .padding(.bottom, 24)
                    .transition(.opacity)
            }
        }
        .onChange(of: fahrt.zweck) { zweck = fahrt.zweck }
        .onChange(of: fahrt.notiz) { notiz = fahrt.notiz }
        .sheet(isPresented: $bearbeiten) {
            FahrtFormular(fahrzeuge: fahrzeuge.filter { $0.aktiv || $0.id == fahrt.fahrzeugId }, vorhanden: fahrt)
        }
        .sheet(isPresented: $tacho) {
            TachoFormular(fahrt: fahrt).presentationDetents([.medium])
        }
        .sheet(isPresented: $teilen) {
            TeilenView(fahrt: fahrt, farbe: Color(hex: fz?.farbe ?? ""))
        }
        .confirmationDialog(zusammenTitel, isPresented: $zusammenFragen, titleVisibility: .visible) {
            if let b = naechste {
                Button("Merge") { zusammenlegen(b) }
            }
        } message: {
            if let b = naechste {
                Text("The trip from \(F.uhrzeit(b.start)) (\(F.km(b.km))) will be appended to this one.")
            } else {
                Text("There is no later trip of yours with this car.")
            }
        }
        .confirmationDialog("Who drove?", isPresented: $fahrerWaehlen, titleVisibility: .visible) {
            ForEach(benutzer.filter { $0.id != Konto.shared.userId && $0.id != Konto.lokal }, id: \.id) { b in
                Button(b.name) {
                    fahrt.fahrerId = b.id
                    fahrt.vorlaeufig = false
                    fahrt.dirty = true
                    speichernUndSync()
                    dismiss()
                }
            }
        } message: {
            Text("The trip then belongs to this person and counts for them. Only they can change it back.")
        }
        .confirmationDialog("Delete trip?", isPresented: $loeschenFragen, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                fahrt.geloescht = true
                fahrt.dirty = true
                try? context.save()
                Task { await SyncManager.shared.sync() }
                dismiss()
            }
        } message: {
            Text("The trip will disappear on all devices.")
        }
    }

    private var zusammenTitel: String { naechste == nil ? String(localized: "No next trip") : String(localized: "Merge trips?") }

    private func speichernUndSync() {
        try? context.save()
        Task { await SyncManager.shared.sync() }
    }

    private func mitfahren(raus: Bool) async {
        guard let a = Konto.shared.anmeldung else { mitFehler = String(localized: "Joining as a passenger requires signing in to the server."); return }
        guard let url = await PocketBase.ersteErreichbare([a.serverUrl, Konto.shared.tailscaleUrl]) else { mitFehler = Fehlertext.offline; return }
        do {
            fahrt.mitfahrer = try await PocketBase.mitfahren(server: url, token: a.token, fahrt: fahrt.id, raus: raus)
            try? context.save()
            mitFehler = nil
        } catch {
            mitFehler = Fehlertext.aus(error, String(localized: "Joining as a passenger"))
        }
    }

    private func sichern() {
        fahrt.zweck = zweck
        fahrt.notiz = notiz.trimmingCharacters(in: .whitespacesAndNewlines)
        fahrt.dirty = true
        try? context.save()
        Task { await SyncManager.shared.sync() }
    }

    /// Nächste eigene Fahrt mit demselben Auto, die sich anhängen lässt.
    private func diagnoseText(_ auto: String, _ d: Diagnose?) -> String {
        var s = String(localized: "Test trip \(auto), \(F.tag(fahrt.start)), \(F.km(fahrt.km))\n")
        for (t, w) in d?.zeilen() ?? [] { s += "\(t): \(w)\n" }
        return s + "\n" + fahrt.diagnose
    }

    private func naechsteFahrt() -> Fahrt? {
        guard let ende = fahrt.ende else { return nil }
        let fahrer = fahrt.fahrerId
        let auto = fahrt.fahrzeugId
        let ohne = fahrt.id
        let test = fahrt.test
        var d = FetchDescriptor<Fahrt>(
            predicate: #Predicate {
                $0.fahrerId == fahrer && $0.fahrzeugId == auto && !$0.geloescht && $0.ende != nil && $0.start >= ende && $0.id != ohne
                    && $0.test == test
            },
            sortBy: [SortDescriptor(\.start)]
        )
        d.fetchLimit = 1
        return try? context.fetch(d).first
    }

    private func zusammenlegen(_ b: Fahrt) {
        let m = FahrtBearbeitung.zusammenlegen(FahrtBearbeitung.Werte(fahrt), FahrtBearbeitung.Werte(b))
        m.schreiben(in: fahrt)
        b.geloescht = true
        b.dirty = true
        try? context.save()
        Task { await SyncManager.shared.sync() }
    }
}

/// Fahrt an einem Punkt der Route teilen (z. B. Zwischenstopp, den die Stillstandserkennung nicht beendet hat).
struct TeilenView: View {
    let fahrt: Fahrt
    let farbe: Color
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var index = 1.0
    @State private var anteilOhneRoute = 0.5

    var body: some View {
        let punkte = Polyline.decode(fahrt.route)
        let mitRoute = punkte.count >= 3
        let i = min(max(Int(index.rounded()), 1), max(punkte.count - 2, 1))
        let anteil = mitRoute ? FahrtBearbeitung.anteilBeiPunkt(punkte, i) : anteilOhneRoute
        let km1 = fahrt.km * anteil

        NavigationStack {
            Form {
                if mitRoute {
                    Section {
                        Map(initialPosition: .automatic, interactionModes: [.zoom, .pan]) {
                            MapPolyline(coordinates: Array(punkte[0...i]))
                                .stroke(farbe, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                            MapPolyline(coordinates: Array(punkte[i...]))
                                .stroke(.gray, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                            Marker("Split", systemImage: "scissors", coordinate: punkte[i]).tint(.orange)
                        }
                        .frame(height: 280)
                        .listRowInsets(EdgeInsets())
                        Slider(value: $index, in: 1...Double(max(punkte.count - 2, 2)), step: 1)
                    }
                } else {
                    Section {
                        Slider(value: $anteilOhneRoute, in: 0.05...0.95)
                    } footer: {
                        Text("This trip has no route; the distance is split proportionally.")
                    }
                }
                Section {
                    LabeledContent("First part", value: F.km(km1))
                    LabeledContent("Second part", value: F.km(fahrt.km - km1))
                } footer: {
                    Text("The time at the split point is estimated from the distance and can be edited afterwards.")
                }
            }
            .navigationTitle("Split trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Split") { teilen(anteil: anteil, punkt: mitRoute ? i : nil) }
                }
            }
            .onAppear { index = Double(max(punkte.count / 2, 1)) }
        }
    }

    private func teilen(anteil: Double, punkt: Int?) {
        let (eins, zwei) = FahrtBearbeitung.teilen(FahrtBearbeitung.Werte(fahrt), anteil: anteil, punkt: punkt)
        eins.schreiben(in: fahrt)
        let neu = Fahrt(fahrzeugId: fahrt.fahrzeugId, fahrerId: fahrt.fahrerId, start: zwei.start)
        neu.zweck = fahrt.zweck
        neu.test = fahrt.test
        zwei.schreiben(in: neu)
        context.insert(neu)
        try? context.save()
        Task { await SyncManager.shared.sync() }
        dismiss()
    }
}
