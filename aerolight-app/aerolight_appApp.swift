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
        let group = WindowGroup {
            ContentView()
        }
        return group.windowResizability(.contentSize)
    }
}



class AppDelegate: NSObject, NSApplicationDelegate {
    static var isFocusingWindow = false
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Configure the window to look like Spotlight
        DispatchQueue.main.async {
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
    
    func applicationDidResignActive(_ notification: Notification) {
        // Don't quit if we're in the process of focusing a window
        // Only quit if we're not focusing AND enough time has passed
        if !AppDelegate.isFocusingWindow {
            // Longer delay to account for workspace switches which take more time
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                if !AppDelegate.isFocusingWindow {
                    NSApplication.shared.terminate(nil)
                }
            }
        }
    }
}

// MARK: - Window Delegate

class WindowDelegate: NSObject, NSWindowDelegate {
    func windowDidResignKey(_ notification: Notification) {
        // Don't auto-quit on resign key - let the app delegate handle it
        // This prevents immediate termination when focusing another window
    }
}
