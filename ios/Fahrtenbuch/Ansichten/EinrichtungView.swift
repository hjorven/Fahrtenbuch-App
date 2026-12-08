import CoreLocation
import SwiftUI

/// Beobachtet die Standort-Berechtigung, damit die Einrichtung sofort reagiert.
@MainActor @Observable
final class StandortRechte: NSObject, CLLocationManagerDelegate {
    @ObservationIgnored private let manager: CLLocationManager
    var status: CLAuthorizationStatus
    var genau: Bool

    override init() {
        let m = CLLocationManager()
        manager = m
        status = m.authorizationStatus
        genau = m.accuracyAuthorization == .fullAccuracy
        super.init()
        m.delegate = self
    }

    func wennInBenutzung() { manager.requestWhenInUseAuthorization() }
    func immer() { manager.requestAlwaysAuthorization() }

    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        let s = m.authorizationStatus
        let g = m.accuracyAuthorization == .fullAccuracy
        Task { @MainActor in
            self.status = s
            self.genau = g
        }
    }
}

/// Einrichtung beim ersten Start: Standort und Standort "Immer".
/// Auf dem iPhone braucht die Live-Aktivität keine Benachrichtigungs-Erlaubnis,
/// und eine Akku-Optimierung wie bei Android gibt es nicht.
struct EinrichtungView: View {
    var fertig: () -> Void
    @State private var rechte = StandortRechte()
    @State private var immerGefragt = false
    @State private var bewegungOk = Bewegung.erlaubt
    @State private var bewegungAbgelehnt = Bewegung.abgelehnt

    private var standortOk: Bool { rechte.status == .authorizedWhenInUse || rechte.status == .authorizedAlways }
    private var immerOk: Bool { rechte.status == .authorizedAlways }
    private var abgelehnt: Bool { rechte.status == .denied || rechte.status == .restricted }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Welcome").font(.largeTitle.bold())
                Text("To record trips reliably, the app needs access to your location. Everything stays on your iPhone until you connect a server.")
                    .foregroundStyle(.secondary)

                schritt(
                    symbol: "location.fill",
                    titel: String(localized: "Location"),
                    text: abgelehnt
                        ? String(localized: "Denied. Please choose \"While Using the App\" under Location in the iOS Settings.")
                        : (standortOk && !rechte.genau
                            ? String(localized: "Please turn on \"Precise Location\", otherwise the route will be inaccurate.")
                            : String(localized: "For route, distance and speed.")),
                    erledigt: standortOk,
                    knopf: abgelehnt ? String(localized: "Settings") : String(localized: "Allow"),
                    aktiv: true
                ) {
                    if abgelehnt { einstellungen() } else { rechte.wennInBenutzung() }
                }

                schritt(
                    symbol: "location.circle.fill",
                    titel: String(localized: "Location always"),
                    text: standortOk
                        ? String(localized: "So the widget, Control Center and Shortcuts can start trips without opening the app. Choose \"Change to Always Allow\" in the prompt.")
                        : String(localized: "Allow location access first."),
                    erledigt: immerOk,
                    knopf: immerGefragt ? String(localized: "Settings") : String(localized: "Allow"),
                    aktiv: standortOk
                ) {
                    if immerGefragt {
                        einstellungen()
                    } else {
                        immerGefragt = true
                        rechte.immer()
                    }
                }

                if Bewegung.verfuegbar {
                    schritt(
                        symbol: "car.fill",
                        titel: String(localized: "Motion"),
                        text: bewegungAbgelehnt
                            ? String(localized: "Denied. In a traffic jam the trip may then end after the standstill time.")
                            : String(localized: "Detects traffic jams: as long as you are sitting in the car, the trip does not end automatically."),
                        erledigt: bewegungOk,
                        knopf: bewegungAbgelehnt ? String(localized: "Settings") : String(localized: "Allow"),
                        aktiv: true
                    ) {
                        if bewegungAbgelehnt {
                            einstellungen()
                        } else {
                            Task {
                                await Bewegung.shared.erfragen()
                                bewegungOk = Bewegung.erlaubt
                                bewegungAbgelehnt = Bewegung.abgelehnt
                            }
                        }
                    }
                }

                Button {
                    fertig()
                } label: {
                    Text(immerOk ? "Let's go" : "Continue")
                        .font(.title3.bold())
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.glassProminent)
                .padding(.top, 8)

                if !immerOk {
                    Text("You can grant missing permissions later under Settings > Permissions.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding()
        }
        .onAppear {
            // Wie bei anderen Apps direkt mit der ersten Abfrage anfangen.
            if rechte.status == .notDetermined { rechte.wennInBenutzung() }
        }
    }

    private func einstellungen() {
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
    }

    @ViewBuilder
    private func schritt(symbol: String, titel: String, text: String, erledigt: Bool,
                         knopf: String, aktiv: Bool, aktion: @escaping () -> Void) -> some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 4) {
                Text(titel).font(.headline)
                Text(text).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if erledigt {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.green)
            } else {
                Button(knopf, action: aktion)
                    .buttonStyle(.glass)
                    .disabled(!aktiv)
            }
        }
        .padding()
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
    }
}
