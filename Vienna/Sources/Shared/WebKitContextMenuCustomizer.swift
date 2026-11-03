//
//  WebKitContextMenuCustomizer.swift
//  Vienna
//
//  Copyright 2021 Tassilo Karge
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

class WebKitContextMenuCustomizer: BrowserContextMenuDelegate {

    func contextMenuItemsFor(purpose: WKWebViewContextMenuContext, existingMenuItems: [NSMenuItem]) -> [NSMenuItem] {

        var menuItems = existingMenuItems
        switch purpose {
        case .link(let url):
            addLinkMenuCustomizations(&menuItems, url)
        case .media(let media):
            addMediaMenuCustomizations(&menuItems, media)
        case let .mediaLink(media, url):
            addLinkMenuCustomizations(&menuItems, url)
            addMediaMenuCustomizations(&menuItems, media)
        default:
            break
        }
        return menuItems
    }

    func addLinkMenuCustomizations(_ menuItems: inout [NSMenuItem], _ url: (URL)) {
        for index in (0...(menuItems.count - 1)).reversed() {
            let id = menuItems[index].identifier
            if id == .WKMenuItemOpenLinkInNewWindow {
                // replace "Open Link in New Window" with open link in the default browser
                let defaultBrowser = getDefaultBrowser() ?? NSLocalizedString("External Browser", comment: "")
                menuItems[index].title = String(format: NSLocalizedString("Open Link in %@", comment: ""), defaultBrowser)
                menuItems[index].identifier = .WKMenuItemOpenLinkInSystemBrowser
                menuItems[index].target = nil
                menuItems[index].representedObject = url
                menuItems[index].action = #selector(processMenuItem(_:))
            }

            if id == .WKMenuItemDownloadLinkedFile {
                menuItems[index].target = nil
                menuItems[index].action = #selector(processMenuItem(_:))
                menuItems[index].representedObject = url
            }
        }
    }

    func addMediaMenuCustomizations(_ menuItems: inout [NSMenuItem], _ url: (URL)) {
        for index in (0...(menuItems.count - 1)).reversed() {
            if let id = menuItems[index].identifier {
                if id == .WKMenuItemDownloadImage || id == .WKMenuItemDownloadMedia || id == .WKMenuItemOpenImageInNewWindow || id == .WKMenuItemOpenMediaInNewWindow {
                    menuItems[index].target = nil
                    menuItems[index].action = #selector(processMenuItem(_:))
                    menuItems[index].representedObject = url
                }
            }
        }
    }

    @objc
    func processMenuItem(_ menuItem: NSMenuItem) {
    // placeholder : this is never called
    // as we are not part of the responder chain
    }

}
