//
//  AppController.h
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

@import Cocoa;

#define APPCONTROLLER ((AppController *)[NSApp delegate])

@class FoldersTree;
@class SearchMethod;
@class Database;
@class Article;
@protocol Browser;

@interface AppController : NSObject <NSApplicationDelegate, NSSeguePerforming> {
#pragma clang diagnostic ignored "-Wobjc-interface-ivars"
    Database *db;
}

@property (nonatomic, copy) NSString *searchString;
@property (nonatomic, getter=isConnecting, readonly) BOOL connecting;
@property (nonatomic, readonly) Article *selectedArticle;
@property (nonatomic, readonly) NSInteger currentFolderId;
@property (nonatomic, readonly) NSString *currentTextSelection;
@property (readonly, nonatomic) NSArray *folders;
@property (weak, nonatomic) FoldersTree *foldersTree;
@property (weak, nonatomic) NSWindow *mainWindow;

- (void)openURLFromString:(NSString *)urlString;
- (void)openURLInDefaultBrowser:(NSURL *)url;
- (void)selectFolder:(NSInteger)folderId;
- (IBAction)reindexDatabase:(id)sender;
- (IBAction)showMainWindow:(id)sender;

@end

@interface AppController (Subscriptions)

- (void)createNewSubscription:(NSString *)urlString underFolder:(NSInteger)parentId;
- (void)createSubscriptionInCurrentLocationForUrl:(NSURL *)url;
- (void)handleEditFolder:(NSNotification *)nc;
- (IBAction)deleteFolder:(id)sender;
- (IBAction)editFolder:(id)sender;
- (IBAction)emptyTrash:(id)sender;
- (IBAction)exportSubscriptions:(id)sender;
- (IBAction)getInfo:(id)sender;
- (IBAction)importSubscriptions:(id)sender;
- (IBAction)newGroupFolder:(id)sender;
- (IBAction)newSmartFolder:(id)sender;
- (IBAction)newSubscription:(id)sender;
- (IBAction)renameFolder:(id)sender;
- (IBAction)unsubscribeFeed:(id)sender;

@end

@interface AppController (Refresh)

- (void)handleCheckFrequencyChange:(NSNotification *)notification;
- (void)handleRefreshStatusChange:(NSNotification *)nc;
- (void)refreshAllSubscriptions;
- (void)scheduleRefreshWithFrequency:(NSInteger)frequency refreshImmediately:(BOOL)refreshImmediately;
- (IBAction)cancelAllRefreshes:(id)sender;
- (IBAction)cancelAllRefreshesToolbar:(id)sender;
- (IBAction)forceRefreshSelectedSubscriptions:(id)sender;
- (IBAction)refreshAllFolderIcons:(id)sender;
- (IBAction)refreshAllSubscriptions:(id)sender;
- (IBAction)refreshSelectedSubscriptions:(id)sender;

@end

@interface AppController (Articles)

- (BOOL)handleKeyDown:(NSEvent *)event;
- (void)clearUndoStack;
- (IBAction)markAllRead:(id)sender;
- (IBAction)markAllSubscriptionsRead:(id)sender;
- (IBAction)openHomePage:(id)sender;
- (IBAction)printDocument:(id)sender;
- (IBAction)skipFolder:(id)sender;
- (IBAction)viewArticlePages:(id)sender;
- (IBAction)viewFirstUnread:(id)sender;
- (IBAction)viewNextUnread:(id)sender;
- (IBAction)viewSourceHomePage:(id)sender;

@end

@interface AppController (Search)

@property (readonly, nonatomic) NSMenu *searchFieldMenu;

- (void)performAllArticlesSearch;
- (void)setSearchMethod:(NSMenuItem *)sender;
- (void)updateSearchPlaceholder;
- (IBAction)localPerformFindPanelAction:(id)sender;
- (IBAction)searchUsingToolbarTextField:(id)sender;
- (IBAction)searchUsingTreeFilter:(id)sender;

@end

@interface AppController (StatusItem)

- (void)handleShowAppInStatusBar:(NSNotification *)nc;
- (void)handleUpdateUnreadCount:(NSNotification *)nc;
- (void)showAppInStatusBar;
- (void)showUnreadCountOnApplicationIconAndWindowTitle;

@end

@interface AppController (Validation) <NSMenuItemValidation, NSToolbarItemValidation>
@end
