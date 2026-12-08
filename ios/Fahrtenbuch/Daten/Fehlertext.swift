import Foundation

/// Einheitliche Fehlermeldungen mit "Was tun?" (Roadmap Nr. 11), gleiche Texte wie in der Android-App.
enum Fehlertext {
    static let offline = String(localized: "Server unreachable. What to do: at home join the Wi-Fi, on the go turn on Tailscale. Nothing is lost, the app uploads later.")

    /// `was` = was gerade nicht ging, z. B. "Speichern".
    static func aus(_ e: Error, _ was: String = String(localized: "That")) -> String {
        guard let f = e as? PBFehler else {
            return e is URLError ? offline : String(localized: "\(was) didn't work. What to do: try again later, otherwise use “Report a problem” in Settings.")
        }
        switch f.status {
        case 0: return offline
        case 401: return String(localized: "Signed out. What to do: sign in again in Settings.")
        case 403: return String(localized: "\(was) is only allowed for your own entries.")
        case 404: return String(localized: "\(was) is not available on the server yet. What to do: update the server (Pi), then try again.")
        case 400: return serverText(f.text) ?? String(localized: "\(was) didn't work, the server rejected the values. What to do: check your input.")
        case 413: return String(localized: "The file is too large. What to do: take the photo again.")
        case 500...599: return String(localized: "The server has a problem right now. What to do: try again later, otherwise use “Report a problem” in Settings.")
        default: return String(localized: "\(was) didn't work (error \(f.status)). What to do: try again later, otherwise “Report a problem”.")
        }
    }

    /// Deutsche Meldung vom Server übernehmen (plausibel.js), technische ("HTTP 400", englisch) nicht.
    private static func serverText(_ t: String) -> String? {
        let t = t.trimmingCharacters(in: .whitespaces)
        if t.isEmpty || t.hasPrefix("HTTP ") || t.hasPrefix("Failed") || t.hasPrefix("Something") { return nil }
        return t
    }

    /// Häufige Fragen für die Hilfe in den Einstellungen.
    static let hilfe: [(String, String)] = [
        (String(localized: "The trip does not start by itself"),
         String(localized: "Allow location “Always” and Motion & Fitness (the connection test shows what is missing). To start via Bluetooth, set up the Shortcuts automation. If all else fails, start the trip with the big button.")),
        (String(localized: "The trip does not end, or ends too early"),
         String(localized: "Change the waiting time under “Automatic trip end”. In a traffic jam nothing ends as long as the iPhone reports “in car”. A trip that ended too early can be merged with the next one from the trip screen.")),
        (String(localized: "“Server unreachable”"),
         String(localized: "At home join the Wi-Fi, on the go turn on Tailscale. Nothing is lost: trips and fill-ups stay on the iPhone and are uploaded later.")),
        (String(localized: "“Signed out”"),
         String(localized: "Sign in again under Account at the top. Forgot your password: on the display under More > Forgot password (with PIN), or ask the admin.")),
        (String(localized: "A trip is missing"),
         String(localized: "Use “Add trip” under Trips. If the iPhone detected a car journey, the home screen shows “Forgot a trip?” with the times.")),
        (String(localized: "The receipt was read incorrectly"),
         String(localized: "Correct the values in the form before saving. The photo stays attached to the entry and is visible to everyone.")),
        (String(localized: "Wrong odometer reading"),
         String(localized: "At the next fill-up, photograph the odometer or enter the reading by hand; it then applies to the car.")),
        (String(localized: "Something else is wrong"),
         String(localized: "“Report a problem” at the top sends your text with the app version, device and the diagnostics of the last test trip to the server. The admin sees it there.")),
    ]
}
