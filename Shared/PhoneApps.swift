import Foundation

/// The apps on the owner's iPhone (from Settings → Apps, December 2026),
/// added to the list once. Links marked "guess" are unconfirmed; if one
/// doesn't open its app, the launcher falls back to a Shortcut named
/// "Open <name>", or the link can be fixed in the edit screen.
enum PhoneApps {
    /// Bump when the list changes so the new entries get added once more.
    static let version = 3

    static let list: [(name: String, url: String)] = [
        ("Amazon", "com.amazon.mobile.shopping://"),
        ("App Store", "itms-apps://"),
        ("Apple Store", "applestore://"),            // guess
        ("Books", "ibooks://"),
        ("Calculator", "calc://"),                   // guess
        ("Calendar", "calshow://"),
        ("Camera", AppList.guessURL(for: "Camera")),  // Shortcut only
        ("Chrome", "googlechrome://"),
        ("Claude", "claude://"),                     // guess
        ("Clock", AppList.guessURL(for: "Clock")),    // Shortcut only
        ("Compass", "compass://"),                   // guess
        ("Contacts", "contacts://"),                 // guess
        ("DoorDash", "doordash://"),
        ("FaceTime", AppList.guessURL(for: "FaceTime")), // Shortcut only
        ("Files", "shareddocuments://"),
        ("Find My", "findmy://"),
        ("Fitness", "fitnessapp://"),                // guess
        ("Freeform", "freeform://"),                 // guess
        ("Games", "games://"),                       // guess
        ("GarageBand", "garageband://"),             // guess
        ("Google Calendar", "googlecalendar://"),
        ("Google Maps", "comgooglemaps://"),
        ("Health", "x-apple-health://"),
        ("Hinge", "hinge://"),                       // guess
        ("iMovie", "imovie://"),                     // guess
        ("Instagram", "instagram://"),
        ("iTunes Store", "itms://"),
        ("Journal", "journal://"),                   // guess
        ("Keynote", "x-keynote-live://"),            // guess
        ("LiveContainer", "livecontainer://"),
        ("Magnifier", "magnifier://"),               // guess
        ("Mail", "message://"),
        ("Maps", "maps://"),
        ("Measure", "measure://"),                   // guess
        ("Messages", "sms:"),
        ("Music", "music://"),
        ("News", "applenews://"),
        ("Notes", "mobilenotes://"),
        ("Numbers", "numbers://"),                   // guess
        ("Pages", "pages://"),                       // guess
        ("Passwords", "passwords://"),               // guess
        ("Phone", "mobilephone://"),
        ("Photos", "photos-redirect://"),
        ("Playground", "imageplayground://"),        // guess
        ("Podcasts", "podcasts://"),
        ("Preview", "preview://"),                   // guess
        ("Prime Video", "aiv://"),
        ("Reminders", "x-apple-reminderkit://"),
        ("Remote", "tvremote://"),                   // guess
        ("Safari", "x-web-search://"),
        ("Settings", "App-prefs:"),
        ("Shortcuts", "shortcuts://"),
        ("Sports", "applesports://"),                // guess
        ("Spotify", "spotify://"),
        ("Stocks", "stocks://"),
        ("Tips", "x-apple-tips://"),                 // guess
        ("Translate", "translate://"),               // guess
        ("TV", "videos://"),
        ("Tsumego", "maedatsumego://"),
        ("Voice Memos", "voicememos://"),            // guess
        ("Wallet", "shoebox://"),
        ("Weather", "weather://"),
        ("WeChat", "weixin://"),
        ("WireGuard", "wireguard://"),               // guess
        ("YouTube", "youtube://"),
    ]
}
