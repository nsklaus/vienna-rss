//
//  AppController+Subscriptions.m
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

@import UniformTypeIdentifiers;

#import "Import.h"
#import "Export.h"
#import "RefreshManager.h"
#import "SmartFolder.h"
#import "NewSubscription.h"
#import "NewGroupFolder.h"
#import "Constants.h"
#import "InfoPanelController.h"
#import "InfoPanelManager.h"
#import "HelperFunctions.h"
#import "Database.h"
#import "FoldersTree.h"
#import "Article.h"
#import "TreeNode.h"
#import "Folder.h"
#import "SubscribeViewController.h"
#import "SubscriptionModel.h"
#import "Vienna-Swift.h"

@implementation AppController (Subscriptions)

/* exportSubscriptions
 * Export the list of RSS subscriptions as an OPML file.
 */
-(IBAction)exportSubscriptions:(id)sender
{
    NSSavePanel *panel = [NSSavePanel savePanel];

    // Create the accessory view
    ExportAccessoryViewController *accessoryController = [[ExportAccessoryViewController alloc] initWithNibName:@"ExportAccessoryViewController"
                                                                                                         bundle:nil];

    // If multiple selections in the folder list, default to selected folders
    // for simplicity.
    if (self.foldersTree.countOfSelectedFolders > 1) {
        accessoryController.mode = ExportModeSelectedFeeds;
    } else {
        accessoryController.mode = ExportModeAllFeeds;
    }

    panel.accessoryView = accessoryController.view;
    panel.allowedContentTypes = @[[UTType typeWithFilenameExtension:@"opml"]];
    [panel beginSheetModalForWindow:self.mainWindow completionHandler:^(NSInteger returnCode) {
        if (returnCode == NSModalResponseOK) {
            [panel orderOut:self];

            NSInteger countExported = [Export exportToFile:panel.URL.path
                                           fromFoldersTree:self.foldersTree
                                                 selection:accessoryController.mode == ExportModeSelectedFeeds
                                                withGroups:accessoryController.preserveFolders];

            if (countExported < 0) {
                NSAlert *alert = [NSAlert new];
                alert.messageText = NSLocalizedString(@"Cannot create export output file", nil);
                alert.informativeText = NSLocalizedString(@"The specified export output file could not be created. Check that it is not locked and no other application is using it.", nil);
                [alert beginSheetModalForWindow:self.mainWindow completionHandler:nil];
            } else {
                // Announce how many we successfully imported
                NSAlert *alert = [NSAlert new];
                alert.alertStyle = NSAlertStyleInformational;
                alert.messageText = NSLocalizedString(@"Export Completed", nil);
                alert.informativeText = [NSString stringWithFormat:NSLocalizedString(@"%d subscriptions successfully exported", nil), (int)countExported];
                [alert runModal];
            }
        }
    }];
}

/* importSubscriptions
 * Import an OPML file which lists RSS feeds.
 */
-(IBAction)importSubscriptions:(id)sender
{
    NSOpenPanel * panel = [NSOpenPanel openPanel];
    [panel beginSheetModalForWindow:self.mainWindow
                  completionHandler: ^(NSInteger returnCode) {

                      if (returnCode == NSModalResponseOK) {
                          [panel orderOut:self];
                          [Import importFromFile:panel.URL.path];
                      }
                  }];
}

/* emptyTrash
 * Delete all articles from the Trash folder.
 */
-(IBAction)emptyTrash:(id)sender
{
    NSAlert *alert = [NSAlert new];
    alert.messageText = NSLocalizedString(@"Are you sure you want to delete the messages in the Trash folder permanently?", nil);
    alert.informativeText = NSLocalizedString(@"You cannot undo this action", nil);
    [alert addButtonWithTitle:NSLocalizedString(@"Empty", @"Title of a button on an alert")];
    [alert addButtonWithTitle:NSLocalizedStringWithDefaultValue(@"cancel.button",
                                                                nil,
                                                                NSBundle.mainBundle,
                                                                @"Cancel",
                                                                @"Title of a button on an alert")];
    [alert beginSheetModalForWindow:self.mainWindow completionHandler:^(NSModalResponse returnCode) {
        if (returnCode == NSAlertFirstButtonReturn) {
            [self clearUndoStack];
            [self->db purgeDeletedArticles];
        }
    }];
}

/* handleEditFolder
 * Respond to an edit folder notification.
 */
-(void)handleEditFolder:(NSNotification *)nc
{
    TreeNode * node = (TreeNode *)nc.object;
    Folder * folder = [db folderFromID:node.nodeId];
    [self doEditFolder:folder];
}

/* editFolder
 * Handles the Edit command
 */
-(IBAction)editFolder:(id)sender
{
    Folder * folder = [db folderFromID:self.foldersTree.actualSelection];
    [self doEditFolder:folder];
}

/* doEditFolder
 * Handles an edit action on the specified folder.
 */
-(void)doEditFolder:(Folder *)folder
{
    if (folder.type == VNAFolderTypeRSS) {
        [self.rssFeed editSubscription:self.mainWindow folderId:folder.itemId];
    } else if (folder.type == VNAFolderTypeSmart) {
        if (!smartFolder) {
            smartFolder = [[SmartFolder alloc] initWithDatabase:db];
        }
        [smartFolder loadCriteria:self.mainWindow folderId:folder.itemId];
    }
}

-(void)createSubscriptionInCurrentLocationForUrl:(NSURL *)url {
    NSInteger parentFolderId = self.foldersTree.groupParentSelection;
    SubscriptionModel *subscription = [[SubscriptionModel alloc] init];
    NSString * verifiedURLString = [subscription verifiedFeedURLFromURL:url].absoluteString;
    [self createNewSubscription:verifiedURLString underFolder:parentFolderId];
}

/* createNewSubscription
 * Create a new subscription for the specified URL under the given parent folder.
 */
-(void)createNewSubscription:(NSString *)urlString underFolder:(NSInteger)parentId
{
    // Replace feed:// with http:// if necessary
    if ([urlString hasPrefix:@"feed://"]) {
        urlString = [NSString stringWithFormat:@"http://%@", [urlString substringFromIndex:7]];
    }

    urlString = cleanedUpUrlFromString(urlString).absoluteString;

    // If the folder already exists, just select it.
    Folder * folder = [db folderFromFeedURL:urlString];
    if (folder != nil) {
        [self.foldersTree selectFolder:folder.itemId];
        return;
    }

    // Create the new folder.
    NSInteger folderId = [db addRSSFolder:[Database untitledFeedFolderName]
                              underParent:parentId
                          subscriptionURL:urlString];
    if (folderId != -1) {
        Folder *folder = [db folderFromID:folderId];
        [RefreshManager.sharedManager refreshSubscriptions:@[folder]
                                ignoringSubscriptionStatus:NO];
    }
}

/* newSubscription
 * Display the pane for a new RSS subscription.
 */
-(IBAction)newSubscription:(id)sender
{
    // This can be triggered from the menu bar icon while Vienna is in the
    // background, so activate the app and show the main window before
    // presenting the sheet on it.
    [NSApp activate];

    [self showMainWindow:self];
    VNASubscribeViewController *viewController = [VNASubscribeViewController instantiateFromStoryboard];
    [self.mainWindow.contentViewController presentViewControllerAsSheet:viewController];
}

/* newSmartFolder
 * Create a new smart folder.
 */
-(IBAction)newSmartFolder:(id)sender
{
    if (!smartFolder) {
        smartFolder = [[SmartFolder alloc] initWithDatabase:db];
    }
    [smartFolder newCriteria:self.mainWindow underParent:self.foldersTree.groupParentSelection];
}

/* newGroupFolder
 * Display the pane for a new group folder.
 */
-(IBAction)newGroupFolder:(id)sender
{
    if (!groupFolder) {
        groupFolder = [[NewGroupFolder alloc] init];
    }
    [groupFolder newGroupFolder:self.mainWindow underParent:self.foldersTree.groupParentSelection];
}

/* renameFolder
 * Renames the current folder
 */
-(IBAction)renameFolder:(id)sender
{
    [self.foldersTree renameFolderWithIdentifier:self.foldersTree.actualSelection];
}

/* deleteFolder
 * Delete the current folder.
 */
-(IBAction)deleteFolder:(id)sender
{
    NSMutableArray * selectedFolders = [NSMutableArray arrayWithArray:self.foldersTree.selectedFolders];
    NSUInteger count = selectedFolders.count;
    NSUInteger index;

    // Show a different prompt depending on whether we're deleting one folder or a
    // collection of them.
    NSString * alertBody = nil;
    NSString * alertTitle = nil;
    BOOL needPrompt = YES;

    if (count == 1) {
        Folder * folder = selectedFolders[0];
        if (folder.type == VNAFolderTypeSmart) {
            alertBody = [NSString stringWithFormat:NSLocalizedString(@"Are you sure you want to delete smart folder \"%@\"? This will not delete the actual articles matched by the search.", nil), folder.name];
            alertTitle = NSLocalizedString(@"Delete smart folder", nil);
        } else if (folder.type == VNAFolderTypeSearch) {
            needPrompt = NO;
        } else if (folder.type == VNAFolderTypeRSS) {
            alertBody = [NSString stringWithFormat:NSLocalizedString(@"Are you sure you want to unsubscribe from \"%@\"? This operation will delete all cached articles.", nil), folder.name];
            alertTitle = NSLocalizedString(@"Delete subscription", nil);
        } else if (folder.type == VNAFolderTypeGroup) {
            alertBody = [NSString stringWithFormat:NSLocalizedString(@"Are you sure you want to delete group folder \"%@\" and all sub folders? This operation cannot be undone.", nil), folder.name];
            alertTitle = NSLocalizedString(@"Delete group folder", nil);
        } else if (folder.type == VNAFolderTypeTrash) {
            return;
        } else {
            NSAssert1(false, @"Unhandled folder type in deleteFolder: %@", [folder name]);
        }
    } else {
        alertBody = [NSString stringWithFormat:NSLocalizedString(@"Are you sure you want to delete all %d selected folders? This operation cannot be undone.", nil), (unsigned int)count];
        alertTitle = NSLocalizedString(@"Delete multiple folders", nil);
    }

    // Get confirmation first
    if (needPrompt) {
        NSAlert *alert = [NSAlert new];
        alert.messageText = alertTitle;
        alert.informativeText = alertBody;
        [alert addButtonWithTitle:NSLocalizedStringWithDefaultValue(@"delete.button",
                                                                    nil,
                                                                    NSBundle.mainBundle,
                                                                    @"Delete",
                                                                    @"Title of a button on an alert")];
        alert.buttons.lastObject.hasDestructiveAction = YES;
        [alert addButtonWithTitle:NSLocalizedStringWithDefaultValue(@"cancel.button",
                                                                    nil,
                                                                    NSBundle.mainBundle,
                                                                    @"Cancel",
                                                                    @"Title of a button on an alert")];
        NSModalResponse alertResponse = [alert runModal];

        if (alertResponse == NSAlertSecondButtonReturn) {
            return;
        }
    }


    if (smartFolder != nil) {
        [smartFolder doCancel:nil];
    }
    if ([(NSControl *)self.foldersTree.mainView abortEditing]) {
        [self.mainWindow makeFirstResponder:self.foldersTree.mainView];
    }


    // Clear undo stack for this action
    [self clearUndoStack];

    // Prompt for each folder for now
    for (index = 0; index < count; ++index) {
        Folder * folder = selectedFolders[index];

        // This little hack is so if we're deleting the folder currently being displayed
        // and there's more than one folder being deleted, we delete the folder currently
        // being displayed last so that the MA_Notify_FolderDeleted handlers that only
        // refresh the display if the current folder is being deleted only trips once.
        if (folder.itemId == self.articleController.currentFolderId && index < count - 1) {
            [selectedFolders insertObject:folder atIndex:count];
            ++count;
            continue;
        }
        if (folder.type != VNAFolderTypeTrash) {
            // Create a status string
            NSString * deleteStatusMsg = [NSString stringWithFormat:NSLocalizedString(@"Deleting folder \"%@\"…", nil), folder.name];
            // TODO: Use KVO
            self.mainWindowController.statusText = deleteStatusMsg;

            // Now call the database to delete the folder.
            [db deleteFolder:folder.itemId];
        }
    }

    // Unread count may have changed
    self.mainWindowController.statusText = nil;
    [self showUnreadCountOnApplicationIconAndWindowTitle];
}

/* getInfo
 * Display the Info panel for the selected feeds.
 */
-(IBAction)getInfo:(id)sender
{
    NSInteger folderId = self.foldersTree.actualSelection;
    if (folderId > 0) {
        [[InfoPanelManager infoWindowManager] showInfoWindowForFolder:folderId
                                                                block:^(InfoPanelController *infoPanelController) {
                                                                    infoPanelController.delegate = self;
                                                                }];
    }
}

/* unsubscribeFeed
 * Subscribe or re-subscribe to a feed.
 */
-(IBAction)unsubscribeFeed:(id)sender
{
    NSArray * selectedFolders = [NSArray arrayWithArray:self.foldersTree.selectedFolders];
    NSInteger count = selectedFolders.count;
    NSInteger index;

    for (index = 0; index < count; ++index) {
        Folder * folder = selectedFolders[index];

        if (folder.isUnsubscribed) {
            // Currently unsubscribed, so re-subscribe locally
            [db clearFlag:VNAFolderFlagUnsubscribed forFolder:folder.itemId];
        } else {
            // Currently subscribed, so unsubscribe locally
            [db setFlag:VNAFolderFlagUnsubscribed forFolder:folder.itemId];
        }
        [NSNotificationCenter.defaultCenter postNotificationName:MA_Notify_FoldersUpdated object:@(folder.itemId)];
    }
}

@end
