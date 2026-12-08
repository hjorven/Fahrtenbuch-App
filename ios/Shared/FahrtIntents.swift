import AppIntents
import Foundation

// Die Intents liegen in App und Widget-Erweiterung. Als LiveActivityIntent laufen sie
// immer im Prozess der App (die App wird dafür im Hintergrund gestartet), deshalb
// greift nur die App-Version wirklich auf die Aufzeichnung zu.

struct FahrtStartenIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Start trip"
    static let description = IntentDescription("Starts recording with the most recently chosen car.")

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        #if !WIDGET
        try await FahrtRecorder.shared.starten()
        #endif
        return .result()
    }
}

struct FahrtBeendenIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "End trip"
    static let description = IntentDescription("Ends the current trip.")

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        #if !WIDGET
        await FahrtRecorder.shared.beenden()
        #endif
        return .result()
    }
}

/// Roadmap Nr. 6: iOS meldet Apps kein Bluetooth-Ereignis. Die Kurzbefehl-Automation "Bluetooth
/// verbunden" ruft deshalb diesen Intent auf, der nur fragt ("Fährst du?") und nie still startet.
struct FahrtFragenIntent: AppIntent {
    static let title: LocalizedStringResource = "Ask: Are you driving?"
    static let description = IntentDescription("Shows a notification with “I'm driving” and “No”. For the automation when connecting to the car's Bluetooth.")
    static let openAppWhenRun = false

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        #if !WIDGET
        await FahrtFrage.zeigen()
        #endif
        return .result()
    }
}

/// Für den Schalter im Kontrollzentrum.
struct FahrtUmschaltenIntent: SetValueIntent, LiveActivityIntent {
    static let title: LocalizedStringResource = "Toggle trip"

    @Parameter(title: "Trip running")
    var value: Bool

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        #if !WIDGET
        if value {
            try await FahrtRecorder.shared.starten()
        } else {
            await FahrtRecorder.shared.beenden()
        }
        #endif
        return .result()
    }
}
