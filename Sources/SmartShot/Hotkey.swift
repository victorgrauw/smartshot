import AppKit
import Carbon.HIToolbox
import SmartShotCore

/// Raccourci clavier global qui ouvre le panneau, où qu'on soit.
final class Hotkey {
    static let shared = Hotkey()
    private static let key = "raccourci"

    struct Combo: Equatable {
        var keyCode: UInt32
        /// Modificateurs au format Carbon.
        var modifiers: UInt32
        /// Ce qu'on affiche : « ⌃⌥⌘S ».
        var label: String
    }

    /// Par défaut ⌃⌥⌘S.
    static let standard = Combo(keyCode: UInt32(kVK_ANSI_S), modifiers: UInt32(controlKey | optionKey | cmdKey),
                                label: "⌃⌥⌘S")

    var onPress: (() -> Void)?
    private var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?

    /// Le raccourci choisi ; nil s'il a été retiré.
    static var combo: Combo? {
        get {
            guard let stored = UserDefaults.standard.dictionary(forKey: key) else { return standard }
            guard let code = stored["touche"] as? Int, let modifiers = stored["modificateurs"] as? Int,
                  let label = stored["nom"] as? String else { return nil }
            return Combo(keyCode: UInt32(code), modifiers: UInt32(modifiers), label: label)
        }
        set {
            if let combo = newValue {
                UserDefaults.standard.set(["touche": Int(combo.keyCode), "modificateurs": Int(combo.modifiers),
                                           "nom": combo.label], forKey: key)
            } else {
                UserDefaults.standard.set([String: Any](), forKey: key)
            }
            shared.register()
        }
    }

    /// Traduit une frappe en raccourci. nil s'il manque ⌘, ⌃ ou ⌥ (une lettre seule ne peut pas servir).
    static func combo(from event: NSEvent) -> Combo? {
        let flags = event.modifierFlags
        var modifiers = 0
        var label = ""
        if flags.contains(.control) { modifiers |= controlKey; label += "⌃" }
        if flags.contains(.option) { modifiers |= optionKey; label += "⌥" }
        if flags.contains(.shift) { modifiers |= shiftKey; label += "⇧" }
        if flags.contains(.command) { modifiers |= cmdKey; label += "⌘" }
        guard modifiers & (controlKey | optionKey | cmdKey) != 0 else { return nil }
        let names: [Int: String] = [kVK_Space: "Espace", kVK_Return: "↩", kVK_Tab: "⇥", kVK_UpArrow: "↑",
                                    kVK_DownArrow: "↓", kVK_LeftArrow: "←", kVK_RightArrow: "→"]
        let name = names[Int(event.keyCode)] ?? (event.charactersIgnoringModifiers ?? "").uppercased()
        guard !name.isEmpty else { return nil }
        return Combo(keyCode: UInt32(event.keyCode), modifiers: UInt32(modifiers), label: label + name)
    }

    func register() {
        if let ref = ref { UnregisterEventHotKey(ref) }
        ref = nil
        if handler == nil {
            var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
                DispatchQueue.main.async { Hotkey.shared.onPress?() }
                return noErr
            }, 1, &type, nil, &handler)
        }
        guard let combo = Self.combo else { return }
        let id = EventHotKeyID(signature: OSType(0x534D5348), id: 1) // « SMSH »
        let status = RegisterEventHotKey(combo.keyCode, combo.modifiers, id, GetApplicationEventTarget(), 0, &ref)
        if status != noErr { Log.error("Raccourci \(combo.label) refusé par macOS (\(status))") }
    }
}
