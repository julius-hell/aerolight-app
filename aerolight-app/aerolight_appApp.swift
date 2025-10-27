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
        }
    }
}
