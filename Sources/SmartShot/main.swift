import AppKit
import SmartShotCore
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let library = Library()
    private let controller = StripController()
    private let shelf = ShelfController()
    private var settingsModel: SettingsModel!
    private var settingsWindow: NSWindow?
    private var gotDocumentClick = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        library.onStoreCreated = { [weak self] store in
            store.onChange = { [weak self, weak store] in
                if let store = store { self?.controller.storeChanged(store) }
            }
            store.onNewCapture = { [weak self, weak store] item in
                // Un fichier vient d'arriver dans un dossier suivi : on le montre au-dessus de son icône.
                guard let self = self, let store = store,
                      let document = self.library.document(for: store.folder) else { return }
                self.controller.showInstant(item, document: document, store: store)
            }
        }
        controller.onOpenSettings = { [weak self] in self?.showSettings() }
        controller.rightInset = { [weak self] screen in self?.shelf.inset(on: screen) ?? 0 }
        Hotkey.shared.onPress = { [weak self] in self?.openFromHotkey() }
        library.load()
        settingsModel = SettingsModel(library: library)
        settingsModel.onScreenChoice = { [weak self] in self?.shelf.refresh() }
        buildMenu()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Log.info("Lancement, \(library.documents.count) dossier(s)")
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            if app?.processIdentifier != ProcessInfo.processInfo.processIdentifier { self?.controller.otherAppActivated() }
            // La colonne des épingles suit l'écran où l'on travaille ; on laisse à la fenêtre le temps d'arriver.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self?.shelf.refresh() }
        }
        shelf.start()
        Hotkey.shared.register()
        Updater.shared.start()
        let defaults = UserDefaults.standard
        let firstRun = !defaults.bool(forKey: Prefs.welcomed)
        if firstRun {
            defaults.set(true, forKey: Prefs.welcomed)
            _ = LoginItem.setEnabled(true)
        }
        let quiet = CommandLine.arguments.contains(LoginItem.quietArgument)
        // Lancée par un clic sur une icône du Dock, l'app montre le panneau ; ouverte directement, ses réglages.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            guard let self = self, !self.gotDocumentClick, firstRun || !quiet else { return }
            self.showSettings()
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        gotDocumentClick = true
        guard let url = urls.first, let document = library.document(at: url) else {
            Log.error("Document illisible : \(urls.first?.path ?? "aucun")")
            return
        }
        controller.handleDockClick(document: document, store: library.store(for: document.folder))
    }

    /// Le raccourci clavier ouvre le dossier des captures (à défaut, le premier dossier).
    private func openFromHotkey() {
        let captures = ScreenCapturePrefs.locationURL.flatMap { library.document(for: $0.standardizedFileURL) }
        guard let document = captures ?? library.document(for: library.defaultFolder) ?? library.documents.first else {
            return
        }
        controller.toggleFromHotkey(document: document, store: library.store(for: document.folder))
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return false
    }

    private func showSettings() {
        if settingsWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: settingsModel)))
            window.title = "SmartShot"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        settingsModel.refresh()
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    /// Une app agent n'affiche pas de barre de menus, mais les raccourcis du menu fonctionnent.
    private func buildMenu() {
        let menu = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Fermer la fenêtre", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        appMenu.addItem(withTitle: "Quitter SmartShot", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        menu.addItem(appItem)
        NSApp.mainMenu = menu
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
