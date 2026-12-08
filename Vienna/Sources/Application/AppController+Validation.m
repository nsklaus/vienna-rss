//
//  AppController+Validation.m
//  Vienna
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

#import "AppController+Private.h"

#import "StringExtensions.h"
#import "SmartFolder.h"
#import "Constants.h"
#import "Preferences.h"
#import "SearchMethod.h"
#import "Database.h"
#import "Article.h"
#import "Field.h"
#import "Folder.h"
#import "Vienna-Swift.h"

@implementation AppController (Validation)

/* validateCommonToolbarAndMenuItems
 * Validation code for items that appear on both the toolbar and the menu. Since these are
 * handled identically, we validate here to avoid duplication of code in two delegates.
 * The return value is YES if we handled the validation here and no further validation is
 * needed, NO otherwise.
 */
-(BOOL)validateCommonToolbarAndMenuItems:(SEL)theAction validateFlag:(BOOL *)validateFlag
{
    BOOL isMainWindowVisible = self.mainWindow.visible;

    *validateFlag = NO;

    if (theAction == @selector(refreshAllSubscriptions:) || theAction == @selector(cancelAllRefreshesToolbar:)) {
        *validateFlag = !db.readOnly;
        return YES;
    }

    if (theAction == @selector(newSubscription:)) {
        *validateFlag = !db.readOnly && isMainWindowVisible;
        return YES;
    }
    if (theAction == @selector(newSmartFolder:)) {
        *validateFlag = !db.readOnly && isMainWindowVisible;
        return YES;
    }
    if (theAction == @selector(skipFolder:)) {
        *validateFlag = !db.readOnly && isMainWindowVisible && db.countOfUnread > 0;
        return YES;
    }
    if (theAction == @selector(getInfo:)) {
        Folder * folder = [db folderFromID:self.foldersTree.actualSelection];
        *validateFlag = (folder.type == VNAFolderTypeRSS) && isMainWindowVisible;
        return YES;
    }
    if (theAction == @selector(forceRefreshSelectedSubscriptions:)) {
        Folder * folder = [db folderFromID:self.foldersTree.actualSelection];
        VNAFolderType folderType = folder.type;
        *validateFlag = (folderType == VNAFolderTypeRSS) && isMainWindowVisible;
        return YES;
    }
    if (theAction == @selector(viewNextUnread:)) {
        *validateFlag = db.countOfUnread > 0 && isMainWindowVisible;
        return YES;
    }
    if (theAction == @selector(markAllRead:)) {
        Folder *folder = [db folderFromID:self.foldersTree.actualSelection];
        if (folder.type == VNAFolderTypeRSS) {
            *validateFlag = folder && folder.unreadCount > 0 && !db.readOnly && isMainWindowVisible;
        } else if (folder.type != VNAFolderTypeTrash) {
            *validateFlag = folder && !db.readOnly && db.countOfUnread > 0 && isMainWindowVisible;
        }
        return YES;
    }
    if (theAction == @selector(emptyTrash:)) {
        *validateFlag = !db.readOnly;
        return YES;
    }
    if (theAction == @selector(searchUsingToolbarTextField:)) {
        *validateFlag = isMainWindowVisible;
    }
    return NO;
}

/* validateToolbarItem
 * Check [theItem identifier] and return YES if the item is enabled, NO otherwise.
 */
-(BOOL)validateToolbarItem:(NSToolbarItem *)toolbarItem
{
    BOOL flag;
    [self validateCommonToolbarAndMenuItems:toolbarItem.action validateFlag:&flag];
    return (flag && (NSApp.active));
}

/* validateMenuItem
 * This is our override where we handle item validation for the
 * commands that we own.
 */
-(BOOL)validateMenuItem:(NSMenuItem *)menuItem
{
    SEL theAction = menuItem.action;
    BOOL isMainWindowVisible = self.mainWindow.visible;
    BOOL flag;

    if ([self validateCommonToolbarAndMenuItems:theAction validateFlag:&flag]) {
        return flag;
    }
    if (theAction == @selector(printDocument:)) {
        if (!isMainWindowVisible) {
            return NO;
        }
        return self.selectedArticle != nil;
    } else if (theAction == @selector(newGroupFolder:)) {
        return !db.readOnly && isMainWindowVisible;
    } else if (theAction == @selector(makeTextStandardSize:)) {
        return NO;
    } else if (theAction == @selector(makeTextLarger:)) {
        return NO;
    } else if (theAction == @selector(makeTextSmaller:)) {
        return NO;
    } else if (theAction == @selector(unsubscribeFeed:)) {
        Folder * folder = [db folderFromID:self.foldersTree.actualSelection];
        if (folder) {
            if (folder.isUnsubscribed) {
                [menuItem setTitle:NSLocalizedString(@"Resubscribe to Feed", nil)];
            } else {
                [menuItem setTitle:NSLocalizedString(@"Unsubscribe from Feed", nil)];
            }
        }
        return folder && (folder.type == VNAFolderTypeRSS) && !db.readOnly && isMainWindowVisible;
    } else if (theAction == @selector(deleteFolder:)) {
        Folder * folder = [db folderFromID:self.foldersTree.actualSelection];
        if (folder.type == VNAFolderTypeSearch) {
            menuItem.title = NSLocalizedStringWithDefaultValue(@"delete.menuItem",
                                                               nil,
                                                               NSBundle.mainBundle,
                                                               @"Delete",
                                                               @"Title of a menu item");
        } else {
            [menuItem setTitle:NSLocalizedString(@"Delete…", @"Title of a menu item")];
        }
        return folder && folder.type != VNAFolderTypeTrash && !db.readOnly && isMainWindowVisible;
    } else if (theAction == @selector(refreshSelectedSubscriptions:)) {
        Folder * folder = [db folderFromID:self.foldersTree.actualSelection];
        return folder && (folder.type == VNAFolderTypeRSS || folder.type == VNAFolderTypeGroup) && !db.readOnly && isMainWindowVisible;
    } else if (theAction == @selector(refreshAllFolderIcons:)) {
        return !self.connecting && !db.readOnly;
    } else if (theAction == @selector(renameFolder:)) {
        Folder * folder = [db folderFromID:self.foldersTree.actualSelection];
        return folder && !db.readOnly && isMainWindowVisible;
    } else if (theAction == @selector(markAllSubscriptionsRead:)) {
        return !db.readOnly && isMainWindowVisible && db.countOfUnread > 0;
    } else if (theAction == @selector(importSubscriptions:)) {
        return !db.readOnly && isMainWindowVisible;
    } else if (theAction == @selector(cancelAllRefreshes:)) {
        return !db.readOnly && self.connecting;
    } else if (theAction == @selector(viewSourceHomePage:)) {
        Article * thisArticle = self.selectedArticle;
        Folder * folder = (thisArticle) ? [db folderFromID:thisArticle.folderId] : [db folderFromID:self.foldersTree.actualSelection];
        return folder && (thisArticle || folder.type == VNAFolderTypeRSS) && (folder.homePage && !folder.homePage.vna_isBlank && isMainWindowVisible);
    } else if (theAction == @selector(viewArticlePages:)) {
        Article * thisArticle = self.selectedArticle;
        if (thisArticle != nil) {
            return (thisArticle.link && !thisArticle.link.vna_isBlank && isMainWindowVisible);
        }
        return NO;
    } else if (theAction == @selector(exportSubscriptions:)) {
        return isMainWindowVisible;
    } else if (theAction == @selector(reindexDatabase:)) {
        return !self.connecting && !db.readOnly && isMainWindowVisible;
    } else if (theAction == @selector(editFolder:)) {
        Folder * folder = [db folderFromID:self.foldersTree.actualSelection];
        return folder && (folder.type == VNAFolderTypeSmart || folder.type == VNAFolderTypeRSS) && !db.readOnly && isMainWindowVisible;
    } else if (theAction == @selector(setSearchMethod:)) {
        Preferences * prefs = [Preferences standardPreferences];
        if (prefs.searchMethod == menuItem.representedObject) {
            menuItem.state = NSControlStateValueOn;
        } else {
            menuItem.state = NSControlStateValueOff;
        }
        return YES;
    } else if (theAction == @selector(openVienna:)) {
        return self.mainWindow.isKeyWindow == false;
    }

    return YES;
}

@end
