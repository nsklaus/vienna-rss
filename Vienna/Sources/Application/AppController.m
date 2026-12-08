//
//  AppController.m
//  Vienna
//
//  Created by Steve on Sat Jan 24 2004.
//  Copyright (c) 2004-2017 Steve Palmer and Vienna contributors. All rights reserved.
//
//  Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//  You may obtain a copy of the License at
//
//  http://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//  See the License for the specific language governing permissions and
//  limitations under the License.
//

#import "AppController+Private.h"

@import os.log;

#import "AppController+Notifications.h"
#import "Import.h"
#import "RefreshManager.h"
#import "StringExtensions.h"
#import "NewSubscription.h"
#import "ActivityPanelController.h"
#import "Constants.h"
#import "Preferences.h"
#import "DownloadManager.h"
#import "HelperFunctions.h"
#import "SearchMethod.h"
#import "Database.h"
#import "NSURL+CaminoExtensions.h"
#import "Article.h"
#import "TreeNode.h"
#import "Field.h"
#import "Folder.h"
#import "SubscribeViewController.h"
#import "Vienna-Swift.h"

#define VNA_LOG os_log_create("--", "AppController")

static NSStoryboardSegueIdentifier const VNAOrderFrontActivityPanelSegueIdentifier = @"OrderFrontActivityPanel";

static void *VNAAppControllerObserverContext = &VNAAppControllerObserverContext;

@implementation AppController

/* awakeFromNib
 * Do all the stuff that only makes sense after our NIB has been loaded and connected.
 */
-(void)awakeFromNib
{
    // We need to register the handlers early to catch events fired on launch.
    NSAppleEventManager *em = [NSAppleEventManager sharedAppleEventManager];
    [em setEventHandler:self
            andSelector:@selector(getUrl:withReplyEvent:)
          forEventClass:kInternetEventClass
             andEventID:kAEGetURL];
}

/* doSafeInitialisation
 * Do the stuff that requires that all NIBs and the database are awoken. I can't find a notification
 * from Cocoa for this so we hack it after applicationDidFinishLaunching
 */
-(void)doSafeInitialisation
{
    if (!didCompleteInitialisation) {
        [self.foldersTree initialiseFoldersTree];

        Preferences * prefs = [Preferences standardPreferences];

        // Restore the most recent layout
        [self.articleController setLayout:prefs.layout];

        // Select the folder and article from the last session
        NSInteger previousFolderId = [prefs integerForKey:MAPref_CachedFolderID];
        NSString * previousArticleGuid = [prefs stringForKey:MAPref_CachedArticleGUID];
        if (previousArticleGuid.vna_isBlank) {
            previousArticleGuid = nil;
        }
        [self.articleController selectFolderAndArticle:previousFolderId guid:previousArticleGuid];

        [self.mainWindow makeFirstResponder:(previousArticleGuid != nil) ? self.articleController.mainArticleView.mainView : self.foldersTree.mainView];

        // 300s (5m) is the minimum refresh frequency.
        if (prefs.refreshFrequency >= 300) {
            [self scheduleRefreshWithFrequency:prefs.refreshFrequency
                            refreshImmediately:prefs.refreshOnStartup];
        } else if (prefs.refreshOnStartup) {
            [self refreshAllSubscriptions];
        }

    }
    didCompleteInitialisation = YES;
}

#pragma mark Accessor Methods

- (NewSubscription *)rssFeed {
    if (!_rssFeed) {
        _rssFeed = [[NewSubscription alloc] initWithDatabase:db];
    }
    return _rssFeed;
}

#pragma mark Application Delegate

/* applicationDidFinishLaunching
 * Handle post-load activities.
 */
-(void)applicationDidFinishLaunching:(NSNotification *)aNot
{
    // Initialize the database
    db = Database.sharedManager;
    if (!db || ![db loadDatabaseStore]) {
        [NSApp terminate:nil];
        return;
    }

    self.mainWindowController = VNAMainWindowController.sharedWindowController;
    self.mainWindow = self.mainWindowController.window;

    self.foldersTree = self.mainWindowController.foldersTree;
    self.foldersTree.controller = self;

    self.articleController = self.mainWindowController.articleController;
    self.articleController.foldersTree = self.foldersTree;

    self.toolbarSearchField = self.mainWindowController.toolbarSearchField;

    // Register a bunch of notifications
    NSNotificationCenter * nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(handleFolderSelection:) name:MA_Notify_FolderSelectionChange object:nil];
    [nc addObserver:self selector:@selector(handleCheckFrequencyChange:) name:MA_Notify_CheckFrequencyChange object:nil];
    [nc addObserver:self selector:@selector(handleEditFolder:) name:MA_Notify_EditFolder object:nil];
    [nc addObserver:self selector:@selector(handleRefreshStatusChange:) name:MA_Notify_RefreshStatus object:nil];
    [nc addObserver:self selector:@selector(handleShowAppInStatusBar:) name:MA_Notify_ShowAppInStatusBarChanged object:nil];
    [nc addObserver:self selector:@selector(handleUpdateUnreadCount:) name:MA_Notify_FoldersUpdated object:nil];
    //Open Reader Notifications

    // Initialize the Sort By and Columns menu
    [self initSortMenu];
    [self initShowInListMenu];

    NSUserDefaults *userDefaults = NSUserDefaults.standardUserDefaults;
    [userDefaults addObserver:self
                   forKeyPath:MAPref_ShowUnreadCounts
                      options:0
                      context:VNAAppControllerObserverContext];

    // Load the styles into the main menu.

    // Show the current unread count on the app icon
    [self showUnreadCountOnApplicationIconAndWindowTitle];

    // Create a menu for the search field
    // The menu title doesn't appear anywhere so we don't localise it. The titles of each
    // item is localised though.
    ((NSSearchFieldCell *)self.toolbarSearchField.cell).searchMenuTemplate = self.searchFieldMenu;

    // Set the placeholder string for the global search field
    SearchMethod * currentSearchMethod = [Preferences standardPreferences].searchMethod;
    self.toolbarSearchField.placeholderString = currentSearchMethod.displayName;

    // Add the app to the status bar if needed.
    [self showAppInStatusBar];

    // User Notification Center delegate
    VNAUserNotificationCenter.current.delegate = self;

    // Hook up the key sequence properly now that all NIBs are loaded.
    self.foldersTree.mainView.nextKeyView = self.articleController.mainArticleView.mainView;

    // Initial call needed to have NWPathMonitor completely set up
    (void)VNANetworkIsReachable();

    // Do safe initialisation.
    [self performSelector:@selector(doSafeInitialisation)
               withObject:nil
               afterDelay:0];

}

/// Handle the notification sent when the application is reopened, such as when
/// the Dock icon is clicked. If the main window was previously hidden, we show
/// it again here.
- (BOOL)applicationShouldHandleReopen:(NSApplication *)sender
                    hasVisibleWindows:(BOOL)flag
{
    if (!didCompleteInitialisation) {
        return NO;
    }

    if (!flag) {
        [self showMainWindow:self];
    }

    return YES;
}

/* applicationShouldTerminate
 * This function is called when the user wants to close Vienna. First we check to see
 * if a connection or import is running and that all articles are saved.
 */
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)sender
{
    if (DownloadManager.sharedInstance.hasActiveDownloads) {
        NSAlert *alert = [NSAlert new];
        alert.messageText = NSLocalizedString(@"One or more downloads are in progress", @"Message text of an alert");
        alert.informativeText = NSLocalizedString(@"If you quit Vienna now, all downloads will stop.", @"Message text of an alert");
        [alert addButtonWithTitle:NSLocalizedString(@"Quit", @"Title of a button on an alert")];
        [alert addButtonWithTitle:NSLocalizedStringWithDefaultValue(@"cancel.button",
                                                                    nil,
                                                                    NSBundle.mainBundle,
                                                                    @"Cancel",
                                                                    @"Title of a button on an alert")];
        NSModalResponse alertResponse = [alert runModal];

        if (alertResponse == NSAlertSecondButtonReturn) {
            [[NSNotificationCenter defaultCenter]  removeObserver:self];
            return NSTerminateCancel;
        }
    }

    if (!didCompleteInitialisation) {
        [[NSNotificationCenter defaultCenter]  removeObserver:self];
        return NSTerminateNow;
    }

    switch ([Preferences.standardPreferences integerForKey:MAPref_EmptyTrashNotification]) {
        case VNAEmptyTrashNone:
            break;

        case VNAEmptyTrashWithoutWarning:
            if (!db.trashEmpty) {
                [db purgeDeletedArticles];
            }
            break;

        case VNAEmptyTrashWithWarning: {
            if (db.trashEmpty) {
                break;
            }

            NSAlert *alert = [NSAlert new];
            alert.messageText = NSLocalizedString(@"There are deleted articles in the trash. Would you like to empty the trash before quitting?", @"Message text of an alert");
            alert.showsSuppressionButton = YES;
            alert.suppressionButton.title = NSLocalizedString(@"Do not show this warning again", @"Title of a checkbox on an alert");
            [alert addButtonWithTitle:NSLocalizedString(@"Empty Trash", @"Title of a button on an alert")];
            [alert addButtonWithTitle:NSLocalizedString(@"Don’t Empty Trash", @"Title of a button on an alert")];
            // The "Don’t Empty Trash" button should respond to the escape key.
            for (NSButton *button in alert.buttons) {
                if (button.tag != NSAlertSecondButtonReturn) {
                    continue;
                }
                unichar escapeKey[] = {0x001B};
                button.keyEquivalent = [NSString stringWithCharacters:escapeKey
                                                               length:1];
            }

            NSModalResponse alertResponse = [alert runModal];

            // The user pressed the "Empty Trash" button.
            if (alertResponse == NSAlertFirstButtonReturn) {
                [db purgeDeletedArticles];
            }

            if (alert.suppressionButton.state == NSControlStateValueOn) {
                Preferences *preferences = Preferences.standardPreferences;
                // The user pressed the "Empty Trash" button
                if (alertResponse == NSAlertFirstButtonReturn) {
                    [preferences setInteger:VNAEmptyTrashWithoutWarning
                                     forKey:MAPref_EmptyTrashNotification];
                // The user pressed the "Don’t Empty Trash" button
                } else if (alertResponse == NSAlertSecondButtonReturn) {
                    [preferences setInteger:VNAEmptyTrashNone
                                     forKey:MAPref_EmptyTrashNotification];
                }
            }
            break;
        }
        default:
            break;
    }

    return NSTerminateNow;
}

- (void)unregisterEventHandlers
{
    NSAppleEventManager* em = [NSAppleEventManager sharedAppleEventManager];
    [em removeEventHandlerForEventClass:kInternetEventClass
                             andEventID:kAEGetURL];
}

/* applicationWillTerminate
 * This is where we put the clean-up code.
 */
-(void)applicationWillTerminate:(NSNotification *)aNotification
{
    [self unregisterEventHandlers];

    if (didCompleteInitialisation) {
        // Put back the original app icon
        [NSApp.dockTile setBadgeLabel:nil];

        // Remember the article list column position, sizes, etc.
        [self.articleController saveTableSettings];
        [self.foldersTree saveFolderSettings];

        // Remove "article" directory in cache
        NSFileManager * fileManager = [NSFileManager defaultManager];
        NSURL * dirUrl = [fileManager.vna_cachesDirectory URLByAppendingPathComponent:@"article"];
        [fileManager removeItemAtURL:dirUrl error:nil];

        [[NSNotificationCenter defaultCenter]  removeObserver:self];
    }
    [db optimizeDatabase];
    [db close];
}

/* applicationSupportsSecureRestorableState [delegate]
 */
-(BOOL)applicationSupportsSecureRestorableState:(NSApplication *)app
{
    // We do not use override NSApplication delegate `initWithCoder` method, nor the methods
    // for restoring application state, so we are fine with SecureCoding.
    return YES;
}

/* openFile [delegate]
 * Called when the user opens a data file associated with Vienna by clicking in the finder or dragging it onto the dock.
 */
-(BOOL)application:(NSApplication *)theApplication openFile:(NSString *)filename
{
    if ([filename.pathExtension isEqualToString:@"opml"]) {
        NSAlert *alert = [NSAlert new];
        alert.messageText = NSLocalizedString(@"Import subscriptions from OPML file?", nil);
        alert.informativeText = NSLocalizedString(@"Do you really want to import the subscriptions from the specified OPML file?", nil);
        [alert addButtonWithTitle:NSLocalizedString(@"Import", @"Title of a button on an alert")];
        [alert addButtonWithTitle:NSLocalizedStringWithDefaultValue(@"cancel.button",
                                                                    nil,
                                                                    NSBundle.mainBundle,
                                                                    @"Cancel",
                                                                    @"Title of a button on an alert")];
        NSModalResponse alertResponse = [alert runModal];

        if (alertResponse == NSAlertFirstButtonReturn) {
            [Import importFromFile:filename];
            return YES;
        } else {
            return NO;
        }
    }
    if ([filename.pathExtension isEqualToString:@"webloc"]) {
        NSURL* url = [NSURL URLFromInetloc:filename];
        if (!self.mainWindow.visible) {
            [self.mainWindow makeKeyAndOrderFront:self];
        }
        if (url != nil && !db.readOnly) {
            VNASubscribeViewController *viewController = [VNASubscribeViewController instantiateFromStoryboard];
            viewController.initialURL = url;
            [self.mainWindow.contentViewController presentViewControllerAsSheet:viewController];
            return YES;
        } else {
            return NO;
        }
    }
    return NO;
}

/* reindexDatabase
 * Reindex the database
 */
-(IBAction)reindexDatabase:(id)sender
{
    [db reindexDatabase];
}

/* getUrl
 * Handle http https URL Scheme passed to applicaton
 */
- (void)getUrl:(NSAppleEventDescriptor *)event
withReplyEvent:(NSAppleEventDescriptor *)replyEvent
{
    NSString *urlStr = [event paramDescriptorForKeyword:keyDirectObject].stringValue;
    if (urlStr) {
        VNASubscribeViewController *viewController = [VNASubscribeViewController instantiateFromStoryboard];
        viewController.initialURL = [NSURL URLWithString:urlStr];
        [self.mainWindow.contentViewController presentViewControllerAsSheet:viewController];
    }
}

/** openURLsInDefaultBrowser
 * Open an array of URLs in whatever the user has registered as their
 * default system browser.
 */
- (void)openURLsInDefaultBrowser:(NSArray<NSURL *> *)urlArray {
    Preferences * prefs = [Preferences standardPreferences];
    BOOL openLinksInBackground = prefs.openLinksInBackground;

    if ([urlArray.firstObject.scheme isEqualToString:@"mailto"]) {
        openLinksInBackground = NO;
    }

    // This line is a workaround for OS X bug rdar://4450641
    if (openLinksInBackground) {
        [self.mainWindow orderFront:self];
    }

    NSWorkspaceOpenConfiguration *configuration = [NSWorkspaceOpenConfiguration configuration];
    configuration.activates = !openLinksInBackground;
    for (NSURL *url in urlArray) {
        if (!url) {
            continue;
        }
        [NSWorkspace.sharedWorkspace openURL:url
                               configuration:configuration
                           completionHandler:^(NSRunningApplication * _Nullable app,
                                               NSError * _Nullable error) {
            if (error) {
                os_log_error(VNA_LOG,
                             "Could not open URL %@ in external browser. Reason: %{public}@",
                             url.path, error.localizedDescription);
            }
        }];
    }
}

/* openURLInDefaultBrowser
 * Open the specified URL in whatever the user has registered as their
 * default system browser.
 */
-(void)openURLInDefaultBrowser:(NSURL *)url
{
    if (url == nil) {
        NSLog(@"Called openURLInDefaultBrowser: with nil url.");
        return;
    }
    [self openURLsInDefaultBrowser:@[url]];
}

/* openURLFromString
 * Open a URL given as a string in the default system browser.
 */
-(void)openURLFromString:(NSString *)urlString
{
    NSURL * theURL = [NSURL URLWithString:urlString];
    if (theURL == nil) {
        theURL = cleanedUpUrlFromString(urlString);
    }
    [self openURLInDefaultBrowser:theURL];
}

/* openVienna
 * Calls into showMainWindow but activates the app first.
 */
- (IBAction)openVienna:(id)sender
{
    [NSApp activate];
    if (NSApp.isActive) {
        [self showMainWindow:sender];
    }
}

/* showMainWindow
 * Display the main window.
 */
-(IBAction)showMainWindow:(id)sender
{
    [self.mainWindow makeKeyAndOrderFront:self];
}

/* initSortMenu
 * Create the sort popup menu.
 */
-(void)initSortMenu
{
    NSMenu * sortSubmenu = [NSMenu new];

    // Add the fields which are sortable to the menu.
    for (Field *field in db.fields) {
        if (field.customizationOptions & VNAFieldCustomizationSorting) {
            NSMenuItem *menuItem = [[NSMenuItem alloc] initWithTitle:field.displayName
                                                              action:@selector(changeSortColumn:)
                                                       keyEquivalent:@""];
            menuItem.representedObject = field;
            [sortSubmenu addItem:menuItem];
        }
    }

    // Add the separator.
    [sortSubmenu addItem:[NSMenuItem separatorItem]];

    // Now add the ascending and descending menu items.
    NSMenuItem *menuItem = [[NSMenuItem alloc] initWithTitle:NSLocalizedString(@"Ascending", nil) action:@selector(changeSortDirection:) keyEquivalent:@""];
    menuItem.representedObject = @YES;
    [sortSubmenu addItem:menuItem];
    menuItem = [[NSMenuItem alloc] initWithTitle:NSLocalizedString(@"Descending", nil) action:@selector(changeSortDirection:) keyEquivalent:@""];
    menuItem.representedObject = @NO;
    [sortSubmenu addItem:menuItem];

    // Set the submenu
    sortByMenu.submenu = sortSubmenu;
}

/* initShowInListMenu
 * Create the Show in List menu: the fields an article row can show.
 */
-(void)initShowInListMenu
{
    NSMenu * showInListSubmenu = [NSMenu new];
    for (Field *field in db.fields) {
        if (field.customizationOptions & VNAFieldCustomizationVisibility) {
            NSMenuItem *menuItem =
                [[NSMenuItem alloc] initWithTitle:field.displayName
                                           action:@selector(toggleFieldVisibility:)
                                    keyEquivalent:@""];
            menuItem.representedObject = field;
            [showInListSubmenu addItem:menuItem];
        }
    }
    showInListMenu.submenu = showInListSubmenu;
}

- (void)observeValueForKeyPath:(NSString *)keyPath
                      ofObject:(id)object
                        change:(NSDictionary<NSKeyValueChangeKey,id> *)change
                       context:(void *)context
{
    if (context != VNAAppControllerObserverContext) {
        [super observeValueForKeyPath:keyPath
                             ofObject:object
                               change:change
                              context:context];
        return;
    }

    if ([object isEqual:NSUserDefaults.standardUserDefaults]) {
        if ([keyPath isEqualToString:MAPref_ShowUnreadCounts]) {
            [self showUnreadCountOnApplicationIconAndWindowTitle];
        }
    }
}

/* folders
 * Return the array of folders.
 */
-(NSArray *)folders
{
    return [db arrayOfAllFolders];
}

/* selectedArticle
 * Returns the current selected article in the article pane.
 */
-(Article *)selectedArticle
{
    return self.articleController.selectedArticle;
}

/* currentFolderId
 * Return the ID of the currently selected folder whose articles are shown in
 * the article window.
 */
-(NSInteger)currentFolderId
{
    return self.articleController.currentFolderId;
}

-(NSString *)currentTextSelection
{
    id target = [NSApp targetForAction:@selector(selectedText)];
    if (target) {
        return [target selectedText];
    }
    return @"";
}

/* selectFolder
 * Select the specified folder.
 */
-(void)selectFolder:(NSInteger)folderId
{
    [self.foldersTree selectFolder:folderId];
}

/* handleFolderSelection
 * Called when the selection changes in the folder pane.
 */
-(void)handleFolderSelection:(NSNotification *)nc
{
    TreeNode *treeNode = nc.object;

    // Call through the controller to display the new folder.
    [self.articleController displayFolder:treeNode.nodeId];
    [self updateSearchPlaceholder];

    // Make sure an adequate responder exists
    if ([self.mainWindow.firstResponder isEqualTo:self.mainWindow]) {
        [self.mainWindow makeFirstResponder:self.foldersTree.mainView];
    }

    // If the user selects the unread-articles smart folder, then clear the
    // relevant user notifications.
    if (treeNode.folder.type == VNAFolderTypeSmart) {
        Criteria *unreadCriteria =
            [[Criteria alloc] initWithField:MA_Field_Read
                               operatorType:VNACriteriaOperatorEqualTo
                                      value:@"No"];
        NSString *predicateFormat = unreadCriteria.predicate.predicateFormat;
        Folder *smartFolder = [db folderForPredicateFormat:predicateFormat];
        if ([smartFolder isEqual:treeNode.folder]) {
            VNAUserNotificationCenter *center = VNAUserNotificationCenter.current;
            [center getDeliveredNotificationsWithCompletionHandler:^(NSArray<VNAUserNotificationResponse *> *responses) {
                NSMutableArray<NSString *> *identifiers = [NSMutableArray array];
                for (VNAUserNotificationResponse *response in responses) {
                    if ([response.userInfo[UserNotificationContextKey] isEqualToString:UserNotificationContextFetchCompleted]) {
                        [identifiers addObject:response.identifier];
                    }
                }
                [center removeDeliveredNotificationsWithIdentifiers:identifiers];
            }];
        }
    }
}

#pragma mark Toolbar and state

/* toolbarItemWithIdentifier
 * Returns the toolbar button that corresponds to the specified identifier.
 */
-(NSToolbarItem *)toolbarItemWithIdentifier:(NSString *)theIdentifier
{
    for (NSToolbarItem * theItem in self.mainWindow.toolbar.visibleItems) {
        if ([theItem.itemIdentifier isEqualToString:theIdentifier]) {
            return theItem;
        }
    }
    return nil;
}

/* isConnecting
 * Returns whether a refresh is in progress.
 */
-(BOOL)isConnecting
{
    return [RefreshManager sharedManager].connecting;
}

#pragma mark Search string

/* searchString
 * Returns the global search string currently in use for the web and article views.
 * Set by the user via the toolbar or the search panel.
 */
-(void)setSearchString:(NSString *)newSearchString
{
    searchString = [newSearchString copy];
    self.toolbarSearchField.stringValue = searchString;
}

/* searchString
 * Returns the global search string currently in use for the web and article views.
 */
-(NSString *)searchString
{
    return searchString;
}

// MARK: Info panel delegate

// This delegate method is called when the user clicks on the validate button
// on the info panel.
- (void)infoPanelControllerWillOpenURL:(nonnull NSURL *)url {
    [self openURLInDefaultBrowser:url];
}

#pragma mark Activity panel

/**
 This delegate method is called when the user clicks on a row in the activity
 panel's table view. This will be used to select a correspondng folder.
 */
- (void)activityPanelControllerDidSelectFolder:(Folder *)folder {
    [self selectFolder:folder.itemId];
}

// MARK: - NSSeguePerforming

- (void)prepareForSegue:(NSStoryboardSegue *)segue sender:(id)sender
{
    if ([segue.identifier isEqualToString:VNAOrderFrontActivityPanelSegueIdentifier]) {
        ActivityPanelController *activityPanelController = segue.destinationController;
        activityPanelController.delegate = self;
    }
}

#pragma mark Dealloc

/* dealloc
 * Clean up and release resources.
 */
-(void)dealloc
{
    NSUserDefaults *userDefaults = NSUserDefaults.standardUserDefaults;
    [userDefaults removeObserver:self
                      forKeyPath:MAPref_ShowUnreadCounts
                         context:VNAAppControllerObserverContext];

    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

@end
