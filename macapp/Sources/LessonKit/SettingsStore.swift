import Foundation
import SwiftUI

/// User preferences. Service credentials are baked into the app at build time
/// (BundledConfig) — the choices here are the AI defaults (summary style and
/// length, AI language, quiz length), the session audio language, the ROV-mode
/// toggle with its default department, all overridable per lesson on import.
/// Google sign-in state lives in GoogleAuthStore (keychain).
@MainActor
public final class SettingsStore: ObservableObject {
    private let defaults: UserDefaults

    /// ROV mode — on by default. Meeting minutes in English instead of lesson
    /// summaries, no quiz feature, and summaries upload to the team's Drive
    /// folders by department. Off restores the standard lesson/quiz app.
    @Published public var rovMode: Bool {
        didSet { defaults.set(rovMode, forKey: "rov.mode") }
    }

    /// Last-used department — the default for new lessons in ROV mode
    /// (Float until the user picks another one).
    @Published public var department: Department {
        didSet { defaults.set(department.rawValue, forKey: "rov.department") }
    }

    @Published public var summaryLength: SummaryLength {
        didSet { defaults.set(summaryLength.rawValue, forKey: "summary.length") }
    }

    @Published public var summaryStyle: SummaryStyle {
        didSet { defaults.set(summaryStyle.rawValue, forKey: "summary.style") }
    }

    /// Language the AI summary and quiz are written in (default for new lessons).
    @Published public var outputLanguage: OutputLanguage {
        didSet { defaults.set(outputLanguage.rawValue, forKey: "output.language") }
    }

    /// Language spoken in new recordings (default for new lessons).
    @Published public var audioLanguage: AudioLanguage {
        didSet { defaults.set(audioLanguage.rawValue, forKey: "audio.language") }
    }

    /// Number of questions per generated quiz. Shares the "quizCount" default
    /// with the New Lesson pane and the quiz button (@AppStorage).
    @Published public var quizCount: Int {
        didSet { defaults.set(quizCount, forKey: "quizCount") }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        rovMode = defaults.object(forKey: "rov.mode") as? Bool ?? true
        department = Department(rawValue: defaults.string(forKey: "rov.department") ?? "") ?? .float
        summaryLength = SummaryLength(rawValue: defaults.string(forKey: "summary.length") ?? "") ?? .standard
        summaryStyle = SummaryStyle(rawValue: defaults.string(forKey: "summary.style") ?? "") ?? .lesson
        outputLanguage = OutputLanguage(rawValue: defaults.string(forKey: "output.language") ?? "") ?? .zhHK
        audioLanguage = AudioLanguage(rawValue: defaults.string(forKey: "audio.language") ?? "") ?? .auto
        let storedCount = defaults.object(forKey: "quizCount") as? Int ?? QuizLength.ten.rawValue
        quizCount = QuizLength(rawValue: storedCount)?.rawValue ?? QuizLength.ten.rawValue
    }

    /// The loopback redirect URI the Google OAuth client must whitelist.
    public static let googleRedirectURI = "http://127.0.0.1:8317/"
}
