import Foundation
import Observation
import Security
import SwiftUI

/// User preferences. The fal.ai key lives in the Keychain; everything else in UserDefaults.
@Observable
final class AppSettings {
    static let shared = AppSettings()

    enum Appearance: String, CaseIterable, Identifiable {
        case system = "System", light = "Light", dark = "Dark"
        var id: Self { self }
        var scheme: ColorScheme? {
            switch self {
            case .system: nil
            case .light: .light
            case .dark: .dark
            }
        }
    }

    enum ExportFormat: String, CaseIterable, Identifiable {
        case png = "PNG", jpg = "JPG"
        var id: Self { self }
    }

    enum MovieChoice: String, CaseIterable { case hevc, h264 }

    private let defaults = UserDefaults.standard

    var falKey: String {
        didSet { Keychain.set(falKey.trimmingCharacters(in: .whitespacesAndNewlines), for: "fal-key") }
    }
    var appearance: Appearance { didSet { defaults.set(appearance.rawValue, forKey: "appearance") } }
    var saveCameraPhotos: Bool { didSet { defaults.set(saveCameraPhotos, forKey: "saveCameraPhotos") } }
    var exportFormat: ExportFormat { didSet { defaults.set(exportFormat.rawValue, forKey: "exportFormat") } }
    var movieFormat: MovieChoice { didSet { defaults.set(movieFormat.rawValue, forKey: "movieFormat") } }
    /// 1, 2 or 3 x the canvas size.
    var exportScale: Double { didSet { defaults.set(exportScale, forKey: "exportScale") } }
    var filenamePrefix: String { didSet { defaults.set(filenamePrefix, forKey: "filenamePrefix") } }
    var pinnedTools: [String] { didSet { defaults.set(pinnedTools, forKey: "pinnedTools") } }
    var recentTools: [String] { didSet { defaults.set(recentTools, forKey: "recentTools") } }
    /// Model id overrides keyed by `AIModel.rawValue`.
    var modelOverrides: [String: String] { didSet { defaults.set(modelOverrides, forKey: "modelOverrides") } }
    var toolUseCounts: [String: Int] { didSet { defaults.set(toolUseCounts, forKey: "toolUseCounts") } }
    var dismissedPinSuggestions: [String] { didSet { defaults.set(dismissedPinSuggestions, forKey: "dismissedPins") } }
    /// By name: the built-in templates get a new id each launch.
    var favouriteTemplates: [String] { didSet { defaults.set(favouriteTemplates, forKey: "favouriteTemplates") } }

    private init() {
        falKey = Keychain.get("fal-key") ?? ""
        appearance = Appearance(rawValue: defaults.string(forKey: "appearance") ?? "") ?? .system
        saveCameraPhotos = defaults.object(forKey: "saveCameraPhotos") as? Bool ?? true
        exportFormat = ExportFormat(rawValue: defaults.string(forKey: "exportFormat") ?? "") ?? .png
        movieFormat = MovieChoice(rawValue: defaults.string(forKey: "movieFormat") ?? "") ?? .hevc
        exportScale = defaults.object(forKey: "exportScale") as? Double ?? 1
        filenamePrefix = defaults.string(forKey: "filenamePrefix") ?? "PixelCraft"
        pinnedTools = defaults.stringArray(forKey: "pinnedTools") ?? ["removeBackground", "aiShadows", "aiBackgrounds"]
        recentTools = defaults.stringArray(forKey: "recentTools") ?? []
        modelOverrides = defaults.dictionary(forKey: "modelOverrides") as? [String: String] ?? [:]
        toolUseCounts = defaults.dictionary(forKey: "toolUseCounts") as? [String: Int] ?? [:]
        dismissedPinSuggestions = defaults.stringArray(forKey: "dismissedPins") ?? []
        favouriteTemplates = defaults.stringArray(forKey: "favouriteTemplates") ?? []
    }

    var hasCloudKey: Bool { !falKey.trimmingCharacters(in: .whitespaces).isEmpty }

    func model(_ model: AIModel) -> String {
        let o = modelOverrides[model.rawValue]?.trimmingCharacters(in: .whitespaces) ?? ""
        return o.isEmpty ? model.defaultID : o
    }

    func noteToolUsed(_ id: String) {
        recentTools.removeAll { $0 == id }
        recentTools.insert(id, at: 0)
        if recentTools.count > 8 { recentTools.removeLast(recentTools.count - 8) }
        toolUseCounts[id, default: 0] += 1
    }

    func togglePin(_ id: String) {
        if pinnedTools.contains(id) { pinnedTools.removeAll { $0 == id } } else { pinnedTools.append(id) }
    }

    func toggleFavourite(template name: String) {
        if favouriteTemplates.contains(name) { favouriteTemplates.removeAll { $0 == name } } else { favouriteTemplates.append(name) }
    }

    func resetTips() { dismissedPinSuggestions = [] }
}

nonisolated enum Keychain {
    static func set(_ value: String, for account: String) {
        let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                   kSecAttrService as String: "PixelCraft",
                                   kSecAttrAccount as String: account]
        SecItemDelete(base as CFDictionary)
        guard !value.isEmpty else { return }
        var add = base
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }

    static func get(_ account: String) -> String? {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                kSecAttrService as String: "PixelCraft",
                                kSecAttrAccount as String: account,
                                kSecReturnData as String: true,
                                kSecMatchLimit as String: kSecMatchLimitOne]
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
