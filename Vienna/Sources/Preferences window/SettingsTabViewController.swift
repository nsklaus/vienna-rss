//
//  SettingsTabViewController.swift
//  Vienna
//
//  Copyright 2024 Eitot
//
//  Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//  You may obtain a copy of the License at
//
//  https://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//  See the License for the specific language governing permissions and
//  limitations under the License.
//

import Cocoa

// This class sizes the settings window to the content of the selected tab, and
// provides fallback images for several toolbar items of the settings window.
@objc(VNASettingsTabViewController)
class SettingsTabViewController: NSTabViewController {

    // The window always takes the size of the selected tab's content, with the
    // top left corner in place: the storyboard sizes of the tabs are ignored.
    override func viewWillAppear() {
        super.viewWillAppear()
        if selectedTabViewItemIndex >= 0 {
            fitWindow(to: tabViewItems[selectedTabViewItemIndex], animate: false)
        }
    }

    override func tabView(_ tabView: NSTabView, willSelect tabViewItem: NSTabViewItem?) {
        // The transition sizes the window from the view's frame
        if let view = tabViewItem?.viewController?.view {
            view.setFrameSize(view.fittingSize)
        }
        super.tabView(tabView, willSelect: tabViewItem)
    }

    override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, didSelect: tabViewItem)
        if let tabViewItem {
            fitWindow(to: tabViewItem, animate: true)
        }
    }

    private func fitWindow(to tabViewItem: NSTabViewItem, animate: Bool) {
        guard let window = view.window, let content = tabViewItem.viewController?.view else {
            return
        }
        var frame = window.frameRect(forContentRect: NSRect(origin: .zero, size: content.fittingSize))
        frame.origin = NSPoint(x: window.frame.minX, y: window.frame.maxY - frame.height)
        window.setFrame(frame, display: true, animate: animate && window.isVisible)
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        guard #unavailable(macOS 15) else {
            return
        }

        tabViewItems.forEach { item in
            updateImage(forTabViewItem: item)
        }
    }

    @available(macOS, obsoleted: 15)
    private func updateImage(forTabViewItem tabViewItem: NSTabViewItem) {
        // macOS 11 to 14
        if #available(macOS 11, *) {
            switch tabViewItem.identifier as? String {
            case "syncing":
                tabViewItem.image = NSImage(
                    systemSymbolName: "arrow.triangle.2.circlepath",
                    accessibilityDescription: nil
                )
            case "articles":
                tabViewItem.image = NSImage(
                    systemSymbolName: "doc.text",
                    accessibilityDescription: nil
                )
            default:
                break
            }
            return
        }

        // macOS 10.15
        switch tabViewItem.identifier as? String {
        case "general":
            tabViewItem.image = NSImage(named: NSImage.preferencesGeneralName)
        case "syncing":
            tabViewItem.image = NSImage(resource: .sync)
        case "updates":
            tabViewItem.image = NSImage(named: NSImage.networkName)
        case "feeds":
            tabViewItem.image = NSImage(named: NSImage.networkName)
        case "articles":
            tabViewItem.image = NSImage(named: NSImage.multipleDocumentsName)
        default:
            return
        }
    }

}
