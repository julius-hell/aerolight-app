//
//  ContentView.swift
//  aerolight-app
//
//  Created by Julius Hell on 27.10.25.
//

import SwiftUI
import AppKit
import Combine

struct ContentView: View {
    @StateObject private var viewModel = WindowListViewModel()
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            // Search field with Spotlight-like styling - Fixed at top
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                    .font(.system(size: 20))
                TextField("Search", text: $viewModel.searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 24))
                    .focused($isSearchFocused)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.black.opacity(0.05))
            .cornerRadius(8)
            .padding(.bottom, 8)

            // The list of windows with scroll-to-selection
            if !viewModel.isLoading {
                if viewModel.filteredWindows.isEmpty {
                    Text("No windows found")
                        .foregroundColor(.secondary)
                        .padding()
                } else {
                    ScrollViewReader { proxy in
                        List {
                            ForEach(Array(viewModel.filteredWindows.enumerated()), id: \.0) { index, window in
                                WindowRow(window: window, isSelected: viewModel.selectedIndex == index)
                                    .id(index)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        viewModel.selectedIndex = index
                                    }
                                    .listRowSeparator(.hidden)
                                    .listRowInsets(EdgeInsets(top: 2, leading: 8, bottom: 2, trailing: 8))
                                    .listRowBackground(Color.clear)
                            }
                        }
                        .listStyle(.plain)
                        .scrollContentBackground(.hidden)
                        .frame(height: 400)
                        .onChange(of: viewModel.selectedIndex) { oldValue, newValue in
                            guard let idx = newValue else { return }
                            withAnimation {
                                proxy.scrollTo(idx, anchor: .center)
                            }
                        }
                    }
                }
            }
        }
        .padding(16)
        .frame(width: 650)
        .background(VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow))
        .task {
            // Start monitoring keys and load windows
            viewModel.startKeyMonitor()
            await viewModel.load()
            // Auto-focus the search field
            isSearchFocused = true
        }
        .onDisappear {
            viewModel.stopKeyMonitor()
        }
    }
}

// MARK: - Window Row View

fileprivate struct WindowRow: View {
    let window: AerospaceWindow
    let isSelected: Bool

    var body: some View {
        HStack {
            Text(window.workspace)
                .font(.caption)
                .foregroundColor(.gray)
            VStack(alignment: .leading, spacing: 2) {
                Text(window.appName)
                    .font(.headline)
                    .foregroundColor(.primary)
                if !window.windowTitle.isEmpty {
                    Text(window.windowTitle)
                        .font(.subheadline)
                        .foregroundColor(.gray)
                        .lineLimit(1)
                } else {
                    Text("-")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                }
            }
            Spacer()
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .background(isSelected ? Color.accentColor.opacity(0.3) : Color.clear)
        .cornerRadius(6)
    }
}

// MARK: - ViewModel

@MainActor
final class WindowListViewModel: ObservableObject {
    @Published var windows: [AerospaceWindow] = []
    @Published var searchText: String = ""
    @Published var selectedIndex: Int? = nil
    @Published var isLoading: Bool = true

    private var eventMonitor: Any?
    private var cancellables = Set<AnyCancellable>()

    init() {
        // Observe changes to searchText and adjust selection to stay within bounds
        $searchText
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self = self else { return }
                let list = self.filteredWindows
                if list.isEmpty {
                    self.selectedIndex = nil
                } else {
                    // clamp selection to valid range or default to 0
                    if let sel = self.selectedIndex, sel >= 0, sel < list.count {
                        // keep current selection
                    } else {
                        self.selectedIndex = 0
                    }
                }
            }
            .store(in: &cancellables)
    }

    var filteredWindows: [AerospaceWindow] {
        // Filter out this app itself
        let withoutSelf = windows.filter { $0.appName != "aerolight-app" }
        
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return withoutSelf }
        return withoutSelf.filter { w in
            w.appName.lowercased().contains(query) ||
            w.windowTitle.lowercased().contains(query) ||
            w.workspace.lowercased().contains(query)
        }
    }

    func load() async {
        isLoading = true
        do {
            let result = try await listAerospaceWindows()
            print("✅ Loaded \(result.count) windows from aerospace")
            windows = result
            print("📝 Window list: \(windows.map { "\($0.appName) - \($0.windowTitle)" })")
            print("🔍 Filtered windows count: \(filteredWindows.count)")
            // reset selection
            if !filteredWindows.isEmpty {
                selectedIndex = 0
            } else {
                selectedIndex = nil
            }
        } catch {
            // For now, print error — you may want to show UI feedback
            print("❌ Failed to load aerospace windows: \(error)")
            windows = []
            selectedIndex = nil
        }
        isLoading = false
    }

    func moveSelection(up: Bool) {
        let list = filteredWindows
        guard !list.isEmpty else { selectedIndex = nil; return }

        let current: Int
        if let sel = selectedIndex, sel >= 0, sel < list.count {
            current = sel
        } else {
            current = up ? list.count : -1
        }

        let next = up ? max(0, current - 1) : min(list.count - 1, current + 1)
        selectedIndex = next
    }

    func handleKeyEvent(_ event: NSEvent) -> Bool {
        // Return true if the event was handled (and should be swallowed)
        switch event.keyCode {
        case 126: // up
            moveSelection(up: true)
            return true
        case 125: // down
            moveSelection(up: false)
            return true
        case 36: // return
            // Trigger action on selected window (focus it)
            if let idx = selectedIndex, idx >= 0, idx < filteredWindows.count {
                let window = filteredWindows[idx]
                Task {
                    do {
                        // Prevent auto-termination during focus
                        await MainActor.run {
                            AppDelegate.isFocusingWindow = true
                        }
                        
                        // First, explicitly activate the target app
                        await MainActor.run {
                            let runningApps = NSWorkspace.shared.runningApplications
                            if let targetApp = runningApps.first(where: { $0.localizedName == window.appName }) {
                                print("🚀 Activating app: \(window.appName)")
                                targetApp.activate(options: [.activateIgnoringOtherApps])
                            }
                        }
                        
                        // Small delay to let the app activation start
                        try await Task.sleep(nanoseconds: 50_000_000) // 50ms
                        
                        // Hide our window now that target app is activating
                        await MainActor.run {
                            if let window = NSApp.windows.first {
                                window.orderOut(nil)
                            }
                        }
                        
                        // Brief additional delay
                        try await Task.sleep(nanoseconds: 50_000_000) // 50ms
                        
                        // Then focus the specific window using aerospace
                        try await focusAerospaceWindow(windowID: window.windowID, appName: window.appName)
                        
                        // Wait for workspace switch to complete
                        try await Task.sleep(nanoseconds: 700_000_000) // 700ms for workspace switches
                        
                        // Focus again to ensure it sticks after workspace switch
                        try await focusAerospaceWindow(windowID: window.windowID, appName: window.appName)
                        
                        // Small delay after second focus
                        try await Task.sleep(nanoseconds: 200_000_000) // 200ms
                        
                        // Deactivate our app before quitting so macOS doesn't try to switch focus
                        await MainActor.run {
                            NSApp.deactivate()
                        }
                        
                        // Brief delay to let deactivation complete
                        try await Task.sleep(nanoseconds: 100_000_000) // 100ms
                        
                        // Now quit the app
                        await MainActor.run {
                            NSApplication.shared.terminate(nil)
                        }
                    } catch {
                        print("Failed to focus window \(window.windowID): \(error)")
                        // Re-enable auto-termination on error
                        await MainActor.run {
                            AppDelegate.isFocusingWindow = false
                        }
                    }
                }
            }
            return true
        case 53: // escape
            NSApplication.shared.terminate(nil)
            return true
        default:
            return false
        }
    }

    // MARK: - Global key monitoring

    func startKeyMonitor() {
        stopKeyMonitor()
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self = self else { return event }
            if self.handleKeyEvent(event) {
                // swallow the event so TextField doesn't also act on it
                return nil
            }
            return event
        }
    }

    func stopKeyMonitor() {
        if let m = eventMonitor {
            NSEvent.removeMonitor(m)
            eventMonitor = nil
        }
    }

    deinit {
        // Clean up event monitor directly (deinit is not main-actor isolated)
        if let m = eventMonitor {
            NSEvent.removeMonitor(m)
        }
        cancellables.forEach { $0.cancel() }
    }
}


// MARK: - Visual Effect Blur

struct VisualEffectBlur: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    var blendingMode: NSVisualEffectView.BlendingMode
    
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }
    
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

#Preview {
    ContentView()
}
