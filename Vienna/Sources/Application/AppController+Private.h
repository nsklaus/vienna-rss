//
//  AppController+Private.h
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

#import "AppController.h"

#import "ActivityPanelController.h"
#import "InfoPanelController.h"

@class ArticleController;
@class NewGroupFolder;
@class NewSubscription;
@class SearchPanel;
@class SmartFolder;
@class VNADispatchTimer;
@class VNAMainWindowController;

NS_ASSUME_NONNULL_BEGIN

/// The state of AppController and the methods its categories share. Each
/// category (Articles, Refresh, Search, StatusItem, Subscriptions, Validation)
/// holds one theme; AppController.m keeps the application lifecycle.
@interface AppController () <InfoPanelControllerDelegate, ActivityPanelControllerDelegate> {
@protected
    IBOutlet NSMenuItem *sortByMenu;
    IBOutlet NSMenuItem *showInListMenu;

    SmartFolder *smartFolder;
    NewGroupFolder *groupFolder;
    SearchPanel *searchPanel;

    NSStatusItem *appStatusItem;
    BOOL didCompleteInitialisation;
    NSString *searchString;
}

@property (nullable, nonatomic) VNADispatchTimer *refreshTimer;
@property (nonatomic) VNAMainWindowController *mainWindowController;
@property (nonatomic) ArticleController *articleController;
@property (weak, nullable, nonatomic) NSSearchField *toolbarSearchField;
@property (nonatomic) NewSubscription *rssFeed;

- (IBAction)openVienna:(id)sender;
- (nullable NSToolbarItem *)toolbarItemWithIdentifier:(NSString *)theIdentifier;
- (void)openURLsInDefaultBrowser:(NSArray<NSURL *> *)urlArray;

@end

NS_ASSUME_NONNULL_END
