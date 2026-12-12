import Foundation
import SwiftUI

enum TaskPingLanguage: String, CaseIterable, Identifiable {
    case english = "en"
    case simplifiedChinese = "zh-Hans"

    static let preferenceKey = "interfaceLanguage"

    var id: Self { self }
    var title: String { self == .english ? "English" : "简体中文" }
    var locale: Locale { Locale(identifier: rawValue) }

    static func current(in defaults: UserDefaults = .standard) -> Self {
        defaults.string(forKey: preferenceKey).flatMap(Self.init(rawValue:)) ?? .english
    }

    func text(_ english: String, _ arguments: CVarArg...) -> String {
        let translation = self == .simplifiedChinese
            ? Self.chineseBundle?.localizedString(forKey: english, value: english, table: nil) ?? english
            : english
        return arguments.isEmpty ? translation : String(format: translation, locale: locale, arguments: arguments)
    }

    private static let chineseBundle: Bundle? = {
        #if SWIFT_PACKAGE
        let resources = Bundle.module
        #else
        let resources = Bundle.main
        #endif
        let name = resources.localizations.first {
            $0.caseInsensitiveCompare(Self.simplifiedChinese.rawValue) == .orderedSame
        }
        guard let name, let url = resources.url(forResource: name, withExtension: "lproj") else { return nil }
        return Bundle(url: url)
    }()
}

private struct TaskPingLanguageKey: EnvironmentKey {
    static let defaultValue = TaskPingLanguage.english
}

extension EnvironmentValues {
    var taskPingLanguage: TaskPingLanguage {
        get { self[TaskPingLanguageKey.self] }
        set { self[TaskPingLanguageKey.self] = newValue }
    }
}
