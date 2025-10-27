//
//  aerolight_appApp.swift
//  aerolight-app
//
//  Created by Julius Hell on 27.10.25.
//

import SwiftUI
import AppKit

@main
struct aerolight_appApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onAppear {
                    configureWindow()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
    }
    
    private func configureWindow() {
        // Configure the window to look like Spotlight
        if let window = NSApplication.shared.windows.first {
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = true
            window.level = .floating
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            
            // Completely hide the titlebar
            window.styleMask.remove(.titled)
            window.styleMask.insert(.borderless)
            window.styleMask.insert(.fullSizeContentView)
            
            // Add rounded corners
            window.contentView?.wantsLayer = true
            window.contentView?.layer?.cornerRadius = 12
            window.contentView?.layer?.masksToBounds = true
            
            // Center the window on screen
            window.center()
            
            // Set up window delegate to detect unfocus
            let delegate = WindowDelegate()
            window.delegate = delegate
            // Keep the delegate alive by storing it
            objc_setAssociatedObject(window, "windowDelegate", delegate, .OBJC_ASSOCIATION_RETAIN)
        }
    }
}

// MARK: - App Delegate

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidResignActive(_ notification: Notification) {
        // Quit when the app loses focus
        NSApplication.shared.terminate(nil)
    }
}

// MARK: - Window Delegate

class WindowDelegate: NSObject, NSWindowDelegate {
    func windowDidResignKey(_ notification: Notification) {
        // Quit when the window loses focus
        NSApplication.shared.terminate(nil)
    }
}
