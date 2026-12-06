import SwiftUI
import UniformTypeIdentifiers

@main
struct GymApp: App {
    @State private var store = JournalStore.shared
    @AppStorage("gym-theme") private var theme = "dark"

    init() {
        // Ask Siri to (re)index the "Log chest in Gym" phrases on every launch.
        GymShortcuts.updateAppShortcutParameters()
    }

    var body: some Scene {
        #if os(macOS)
        Window("Gym", id: "main") { root.frame(minWidth: 820, minHeight: 650) }
            .defaultSize(width: 1280, height: 850)
            .commands {
                CommandGroup(replacing: .newItem) {
                    Button("Log Today") { store.openWorkout(Day.today) }.keyboardShortcut("n")
                }
                CommandGroup(after: .sidebar) {
                    ForEach(Array(Page.allCases.enumerated()), id: \.element) { i, page in
                        Button(page.title) { store.page = page }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)")))
                    }
                }
            }
        #else
        WindowGroup { root }
        #endif
    }

    private var root: some View {
        RootView()
            .environment(store)
            .environment(\.palette, theme == "light" ? .light : .dark)
            .preferredColorScheme(theme == "light" ? .light : .dark)
            .tint(Color(hex: 0xffd60a))
    }
}

struct RootView: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.palette) private var p
    @State private var transfer = BackupTransfer()

    var body: some View {
        @Bindable var store = store
        content
            .overlay(alignment: .bottom) {
                if let toast = store.toast { ToastView(text: toast).padding(.bottom, Metrics.isCompact ? 70 : 28) }
            }
            .sheet(isPresented: Binding(get: { store.workoutDate != nil }, set: { if !$0 { store.workoutDate = nil } })) {
                if let date = store.workoutDate { WorkoutSheet(date: date).gymSheet(width: 800) }
            }
            .backupTransfer(transfer)
    }

    @ViewBuilder private var content: some View {
        @Bindable var store = store
        #if os(macOS)
        NavigationSplitView {
            Sidebar(transfer: transfer)
                .navigationSplitViewColumnWidth(min: 220, ideal: 240, max: 280)
        } detail: {
            PageScroll(page: store.page, wide: true)
                .navigationTitle("")
                .toolbarBackground(.hidden, for: .windowToolbar)
        }
        .background(p.paper)
        #else
        TabView(selection: $store.page) {
            ForEach(Page.allCases) { page in
                PageScroll(page: page, wide: false, transfer: transfer)
                    .tabItem { Label(page.title, systemImage: page.symbol) }
                    .tag(page)
            }
        }
        #endif
    }
}

/// One page: header (title, theme, Log today) above the page's content.
struct PageScroll: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.palette) private var p
    var page: Page
    var wide: Bool
    var transfer: BackupTransfer? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if store.readOnly {
                    Text("Your saved journal could not be read. This is a read-only preview; no existing data has been replaced. Restore a valid Gym backup to continue.")
                        .font(.gym(13)).foregroundStyle(Color(hex: 0x1c1c1e))
                        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0xffd60a)))
                        .padding(.bottom, 16)
                }
                Header(page: page, wide: wide).padding(.bottom, wide ? 25 : 20)
                switch page {
                case .calendar: CalendarScreen(wide: wide)
                case .insights: InsightsScreen(wide: wide)
                case .profile:
                    ProfileScreen(wide: wide)
                    if let transfer, !wide { DataPanel(transfer: transfer).padding(.top, 20) }
                }
            }
            .padding(.horizontal, wide ? 34 : 16)
            .padding(.top, wide ? 30 : 12)
            .padding(.bottom, 40)
            .frame(maxWidth: 1240)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.immediately)
        .keyboardDoneButton()
        .background(p.paper.ignoresSafeArea())
    }
}

struct Header: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.palette) private var p
    @AppStorage("gym-theme") private var theme = "dark"
    var page: Page
    var wide: Bool

    var body: some View {
        if wide {
            HStack {
                title
                Spacer()
                themeToggle
                logToday
            }
        } else {
            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    title
                    Spacer()
                    if page == .calendar { BrandMark(size: 28) }
                }
                HStack { themeToggle; Spacer(); logToday }
            }
        }
    }

    private var title: some View {
        Text(page.title).font(.gym(wide ? 30 : 30, .bold)).foregroundStyle(p.text).accessibilityAddTraits(.isHeader)
    }

    private var themeToggle: some View {
        let dark = theme != "light"
        return Button { withAnimation(.easeInOut(duration: 0.2)) { theme = dark ? "light" : "dark" } } label: {
            HStack(spacing: 8) {
                Image(systemName: dark ? "sun.max.fill" : "moon.fill").foregroundStyle(dark ? Color(hex: 0xffc83d) : p.secondary)
                Text(dark ? "Light" : "Dark")
            }
        }
        .buttonStyle(SecondaryButtonStyle())
        .accessibilityLabel(dark ? "Switch to light mode" : "Switch to dark mode")
    }

    private var logToday: some View {
        Button { store.openWorkout(Day.today) } label: {
            HStack(spacing: 12) { Text("Log today"); Image(systemName: "plus").font(.system(size: 12, weight: .bold)) }
        }
        .buttonStyle(PrimaryButtonStyle())
    }
}

#if os(macOS)
struct Sidebar: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.palette) private var p
    var transfer: BackupTransfer

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BrandMark(size: 35).padding(.horizontal, 6).padding(.bottom, 34)
            VStack(spacing: 4) {
                ForEach(Page.allCases) { page in
                    let on = store.page == page
                    Button { store.page = page } label: {
                        HStack(spacing: 12) {
                            Image(systemName: page.symbol).frame(width: 18)
                            Text(page.title)
                            Spacer()
                        }
                        .font(.gym(14, on ? .semibold : .regular))
                        .foregroundStyle(on ? p.navActiveText : p.secondary)
                        .padding(.horizontal, 15).padding(.vertical, 11)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(on ? p.navActive : .clear))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            Spacer()
            DataActions(transfer: transfer)
        }
        .padding(.horizontal, 19).padding(.vertical, 24)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(p.sidebar)
    }
}
#endif

// MARK: Backup and restore

@Observable
final class BackupTransfer {
    var exporting = false
    var importing = false
    var document: JournalDocument?
    var pendingRestore: Journal?
}

struct JournalDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct DataActions: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.palette) private var p
    var transfer: BackupTransfer

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle().fill(store.readOnly ? Color(hex: 0xff8a7a) : Color(hex: 0x7bd88f)).frame(width: 7, height: 7)
                Text(store.readOnly ? "Saved data needs attention" : "Saved on this device").font(.gym(12)).foregroundStyle(p.secondary)
            }
            Button {
                if let data = store.exportData() { transfer.document = JournalDocument(data: data); transfer.exporting = true }
            } label: { HStack { Text("Back up your data"); Spacer(); Image(systemName: "arrow.up.right") } }
            .buttonStyle(SecondaryButtonStyle())
            Button { transfer.importing = true } label: { HStack { Text("Restore a backup"); Spacer(); Image(systemName: "arrow.down.left") } }
                .buttonStyle(SecondaryButtonStyle())
        }
    }
}

struct DataPanel: View {
    var transfer: BackupTransfer
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PanelTitle("Your data", subtitle: "Everything stays on this iPhone. Back up to Files to keep a copy.")
            DataActions(transfer: transfer)
        }
        .panel(padding: 18)
    }
}

extension View {
    func backupTransfer(_ t: BackupTransfer) -> some View { modifier(BackupTransferModifier(transfer: t)) }
}

private struct BackupTransferModifier: ViewModifier {
    @Environment(JournalStore.self) private var store
    @Bindable var transfer: BackupTransfer

    func body(content: Content) -> some View {
        content
            .fileExporter(isPresented: $transfer.exporting, document: transfer.document, contentType: .json,
                          defaultFilename: "gym-journal-\(Day.today).json") { result in
                if case .failure(let error) = result { store.notify("Could not export history: \(error.localizedDescription)") }
            }
            .fileImporter(isPresented: $transfer.importing, allowedContentTypes: [.json]) { result in
                guard case .success(let url) = result else { return }
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                do {
                    let data = try Data(contentsOf: url)
                    transfer.pendingRestore = try Core.decodeBackup(data)
                } catch {
                    store.notify("That file is not a valid Gym backup. No data was changed.")
                }
            }
            .alert("Restore this backup?", isPresented: Binding(get: { transfer.pendingRestore != nil }, set: { if !$0 { transfer.pendingRestore = nil } })) {
                Button("Cancel", role: .cancel) {}
                Button("Restore", role: .destructive) {
                    if let j = transfer.pendingRestore { store.restore(j) }
                }
            } message: {
                Text("This replaces the journal on this device, including exercise defaults and measurements. Export your current data first if you want to keep a copy.")
            }
    }
}
