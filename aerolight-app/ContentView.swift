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

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("Search", text: $viewModel.searchText)
                    .textFieldStyle(.plain)
                    .font(.largeTitle)
            }
            .padding(8)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(6)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color(NSColor.separatorColor), lineWidth: 0.5)
            )

            // The list of windows with scroll-to-selection
            ScrollViewReader { proxy in
                List {
                    ForEach(Array(viewModel.filteredWindows.enumerated()), id: \.0) { index, window in
                        WindowRow(window: window, isSelected: viewModel.selectedIndex == index)
                            .id(index)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                viewModel.selectedIndex = index
                            }
                    }
                }
                .listStyle(.plain)
                .frame(minHeight: 200)
                .onChange(of: viewModel.selectedIndex) { oldValue, newValue in
                    guard let idx = newValue else { return }
                    withAnimation {
                        proxy.scrollTo(idx, anchor: .center)
                    }
                }
            }
        }
        .padding()
        .task {
            // Start monitoring keys and load windows
            viewModel.startKeyMonitor()
            await viewModel.load()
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
                .foregroundColor(.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(window.appName)
                    .font(.headline)
                if !window.windowTitle.isEmpty {
                    Text(window.windowTitle)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer()
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .background(isSelected ? Color.accentColor.opacity(0.2) : Color.clear)
        .cornerRadius(6)
    }
}

// MARK: - ViewModel

@MainActor
final class WindowListViewModel: ObservableObject {
    @Published var windows: [AerospaceWindow] = []
    @Published var searchText: String = ""
    @Published var selectedIndex: Int? = nil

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
        do {
            let result = try await listAerospaceWindows()
            windows = result
            // reset selection
            if !filteredWindows.isEmpty {
                selectedIndex = 0
            } else {
                selectedIndex = nil
            }
        } catch {
            // For now, print error — you may want to show UI feedback
            print("Failed to load aerospace windows: \(error)")
            windows = []
            selectedIndex = nil
        }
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
                        try await focusAerospaceWindow(windowID: window.windowID)
                    } catch {
                        print("Failed to focus window \(window.windowID): \(error)")
                    }
                }
            }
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


#Preview {
    ContentView()
}
