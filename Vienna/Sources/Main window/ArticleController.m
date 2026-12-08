//
//  ArticleController.m
//  Vienna
//
//  Created by Steve on 5/6/06.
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

#import "ArticleController.h"

@import os.log;

#import "AppController.h"
#import "Field.h"
#import "Preferences.h"
#import "Constants.h"
#import "Database.h"
#import "ArticleRef.h"
#import "ArticleListView.h"
#import "FoldersTree.h"
#import "Article.h"
#import "Folder.h"
#import "BackTrackArray.h"
#import "StringExtensions.h"
#import "FilterBarViewController.h"
#import "Vienna-Swift.h"

#define VNA_LOG os_log_create("--", "ArticleController")

static void *VNAArticleControllerObserverContext = &VNAArticleControllerObserverContext;

@interface ArticleController ()

@property (weak, nonatomic) VNAFilterBarViewController *filterBarViewController;

@property (readwrite, copy, nonatomic) NSString *filterModeLabel;
@property (copy, nonatomic) NSString *filterString;

-(NSArray<Article *> *)applyFilter:(NSArray<Article *> *)unfilteredArray;
-(void)setSortColumnIdentifier:(NSString *)str;
-(void)innerMarkReadByArray:(NSArray *)articleArray readFlag:(BOOL)readFlag;
-(void)innerMarkFlaggedByArray:(NSArray *)articleArray flagged:(BOOL)flagged;

@end

@implementation ArticleController {
    NSView<ArticleBaseView> *mainArticleView;
    NSArray *currentArrayOfArticles;
    NSArray *folderArrayOfArticles;
    NSInteger currentFolderId;
    NSDictionary *articleSortSpecifiers;
    NSString *sortColumnIdentifier;
    BackTrackArray *backtrackArray;
    BOOL isBacktracking;
    Article *articleToPreserve;
    NSString *guidOfArticleToSelect;
    BOOL firstUnreadArticleRequired;
}

@synthesize mainArticleView, currentArrayOfArticles, folderArrayOfArticles, articleSortSpecifiers, backtrackArray;

/* init
 * Initialise.
 */
-(instancetype)init
{
    if ((self = [super init]) != nil) {
        isBacktracking = NO;
        currentFolderId = -1;
        articleToPreserve = nil;
        guidOfArticleToSelect = nil;
        firstUnreadArticleRequired = NO;
        _filterModeLabel = @"";

        // Set default values to generate article sort descriptors
        articleSortSpecifiers = @{
                                  MA_Field_Folder: @{
                                          @"key": @"containingFolder.name",
                                          @"selector": NSStringFromSelector(@selector(compare:))
                                          },
                                  MA_Field_Read: @{
                                          @"key": @"isRead",
                                          @"selector": NSStringFromSelector(@selector(compare:))
                                          },
                                  MA_Field_Flagged: @{
                                          @"key": @"isFlagged",
                                          @"selector": NSStringFromSelector(@selector(compare:))
                                          },
                                  MA_Field_LastUpdate: @{
                                          @"key": [@"articleData." stringByAppendingString:MA_Field_LastUpdate],
                                          @"selector": NSStringFromSelector(@selector(compare:))
                                          },
                                  MA_Field_PublicationDate: @{
                                          @"key": [@"articleData." stringByAppendingString:MA_Field_PublicationDate],
                                          @"selector": NSStringFromSelector(@selector(compare:))
                                          },
                                  MA_Field_Author: @{
                                          @"key": [@"articleData." stringByAppendingString:MA_Field_Author],
                                          @"selector": NSStringFromSelector(@selector(caseInsensitiveCompare:))
                                          },
                                  MA_Field_Subject: @{
                                          @"key": [@"articleData." stringByAppendingString:MA_Field_Subject],
                                          @"selector": NSStringFromSelector(@selector(vna_caseInsensitiveNumericCompare:))
                                          },
                                  MA_Field_Link: @{
                                          @"key": [@"articleData." stringByAppendingString:MA_Field_Link],
                                          @"selector": NSStringFromSelector(@selector(caseInsensitiveCompare:))
                                          },
                                  MA_Field_Summary: @{
                                          @"key": [@"articleData." stringByAppendingString:MA_Field_Summary],
                                          @"selector": NSStringFromSelector(@selector(caseInsensitiveCompare:))
                                          },
                                  MA_Field_HasEnclosure: @{
                                          @"key": @"hasEnclosure",
                                          @"selector": NSStringFromSelector(@selector(compare:))
                                          },
                                  MA_Field_Enclosure: @{
                                          @"key": @"enclosure",
                                          @"selector": NSStringFromSelector(@selector(caseInsensitiveCompare:))
                                          },
                                  };

        // Pre-set sort to what was saved in the preferences
        Preferences * prefs = [Preferences standardPreferences];
        [self setSortColumnIdentifier:[prefs stringForKey:MAPref_SortColumn]];

        // Create a backtrack array
        backtrackArray = [[BackTrackArray alloc] initWithMaximum:prefs.backTrackQueueSize];

        // Register for notifications
        NSNotificationCenter * nc = [NSNotificationCenter defaultCenter];
        [nc addObserver:self selector:@selector(handleArticleListContentChange:) name:MA_Notify_ArticleListContentChange object:nil];
        [nc addObserver:self selector:@selector(handleArticleListStateChange:) name:MA_Notify_ArticleListStateChange object:nil];
        [nc addObserver:self
               selector:@selector(folderNameChanged:)
                   name:MA_Notify_FolderNameChanged
                 object:nil];

        NSUserDefaults *userDefaults = NSUserDefaults.standardUserDefaults;
        [userDefaults addObserver:self
                       forKeyPath:MAPref_FilterMode
                          options:NSKeyValueObservingOptionNew
                          context:VNAArticleControllerObserverContext];
        [userDefaults addObserver:self
                       forKeyPath:MAPref_ShowFilterBar
                          options:NSKeyValueObservingOptionNew
                          context:VNAArticleControllerObserverContext];
    }
    return self;
}

-(void)loadView {
    self.view = [self mainArticleView];
}

/* setLayout
 * Changes the layout of the panes.
 */
-(void)setLayout:(NSInteger)newLayout
{
    Article * currentSelectedArticle = self.selectedArticle;

    self.mainArticleView = self.articleListView;
    self.filterBarViewController = self.articleListView.filterBarViewController;

    [self setFilterBarState:Preferences.standardPreferences.showFilterBar
              withAnimation:NO];

    [self loadView];
    [Preferences standardPreferences].layout = newLayout;
    if (currentSelectedArticle != nil) {
        [self selectFolderAndArticle:currentFolderId guid:currentSelectedArticle.guid];
        [self ensureSelectedArticle];
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:MA_Notify_ArticleViewChange object:nil];

    // Show the view of the current layout in the main window.
    [self.containerView.subviews makeObjectsPerformSelector:@selector(removeFromSuperview)];
    self.view.frame = self.containerView.bounds;
    self.view.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    [self.containerView addSubview:self.view];

    self.foldersTree.mainView.nextKeyView = self.mainArticleView.mainView;
    if (self.selectedArticle == nil) {
        [self.view.window makeFirstResponder:self.foldersTree.mainView];
    } else {
        [self.view.window makeFirstResponder:self.mainArticleView.mainView];
    }
}

/* currentFolderId
 * Returns the ID of the current folder being displayed by the view.
 */
-(NSInteger)currentFolderId
{
    return currentFolderId;
}

/* markedArticleRange
 * Retrieve an array of selected articles.
 * from the article list.
 */
-(NSArray *)markedArticleRange
{
    return mainArticleView.markedArticleRange;
}

/* itemsForMarkedRange
 */
-(NSArray *)itemsForMarkedRange
{
    return mainArticleView.itemsForMarkedRange;
}

/* saveTableSettings
 * Save selected article and folder
 * and, for relevant layouts, table settings
 */
-(void)saveTableSettings
{
    [mainArticleView saveTableSettings];
}

/* selectedArticle
 * Returns the currently selected article from the article list.
 */
-(Article *)selectedArticle
{
    return mainArticleView.selectedArticle;
}

/* allArticles
 * Returns the current filtered and sorted article array.
 */
-(NSArray *)allArticles
{
    return currentArrayOfArticles;
}

/* ensureSelectedArticle
 * Ensures that an article is selected in the list and that any selected
 * article is scrolled into view.
 */
-(void)ensureSelectedArticle
{
    [mainArticleView ensureSelectedArticle];
}

/* sortColumnIdentifier
 * Returns the name of the column on which we're currently sorting.
 */
-(NSString *)sortColumnIdentifier
{
    return sortColumnIdentifier;
}

/* setSortColumnIdentifier
 * Sets the name of the column on which we're currently sorting.
 */
-(void)setSortColumnIdentifier:(NSString *)str
{
    sortColumnIdentifier = str;
}

/* sortByIdentifier
 * Sort by the column indicated by the specified column name.
 */
-(void)sortByIdentifier:(NSString *)columnName
{
    Preferences * prefs = [Preferences standardPreferences];
    NSMutableArray * descriptors = [NSMutableArray arrayWithArray:prefs.articleSortDescriptors];

    if ([sortColumnIdentifier isEqualToString:columnName]) {
        descriptors[0] = [descriptors[0] reversedSortDescriptor];
    } else {
        [self setSortColumnIdentifier:columnName];
        [prefs setObject:sortColumnIdentifier forKey:MAPref_SortColumn];
        NSSortDescriptor * sortDescriptor;
        NSDictionary * specifier = [articleSortSpecifiers valueForKey:sortColumnIdentifier];
        NSUInteger index = [[descriptors valueForKey:@"key"] indexOfObject:[specifier valueForKey:@"key"]];

        if (index == NSNotFound) {
            // Dates should be sorted initially in descending order
            // MIGHT DO : Add a key to articleSortSpecifiers for a default sort order
            BOOL ascending = [columnName isEqualToString:MA_Field_PublicationDate] || [columnName isEqualToString:MA_Field_LastUpdate] ? NO : YES;
            sortDescriptor = [[NSSortDescriptor alloc] initWithKey:[specifier valueForKey:@"key"] ascending:ascending selector:NSSelectorFromString([specifier valueForKey:@"selector"])];
        } else {
            sortDescriptor = descriptors[index];
            [descriptors removeObjectAtIndex:index];
        }
        [descriptors insertObject:sortDescriptor atIndex:0];
    }
    prefs.articleSortDescriptors = descriptors;
    [mainArticleView refreshFolder:VNARefreshSortAndRedraw];
}

/* sortIsAscending
 * Returns YES if the sort direction is currently set to ascending.
 */
-(BOOL)sortIsAscending
{
    Preferences * prefs = [Preferences standardPreferences];
    NSMutableArray * descriptors = [NSMutableArray arrayWithArray:prefs.articleSortDescriptors];
    NSSortDescriptor * sortDescriptor = descriptors[0];
    BOOL ascending = sortDescriptor.ascending;

    return ascending;
}

/* sortAscending
 * Sort by the direction indicated.
 */
-(void)sortAscending:(BOOL)newAscending
{
    Preferences * prefs = [Preferences standardPreferences];
    NSMutableArray * descriptors = [NSMutableArray arrayWithArray:prefs.articleSortDescriptors];
    NSSortDescriptor * sortDescriptor = descriptors[0];

    BOOL existingAscending = sortDescriptor.ascending;
    if ( newAscending != existingAscending ) {
        descriptors[0] = sortDescriptor.reversedSortDescriptor;
        prefs.articleSortDescriptors = descriptors;
        [mainArticleView refreshFolder:VNARefreshSortAndRedraw];
    }
}

/* sortArticles
 * Re-orders the articles in currentArrayOfArticles by the current sort order
 */
-(void)sortArticles
{
    Preferences *preferences = Preferences.standardPreferences;
    @try {
        NSArray *sortDescriptors = preferences.articleSortDescriptors;
        NSArray *sortedArrayOfArticles  = [currentArrayOfArticles sortedArrayUsingDescriptors:sortDescriptors];
        NSAssert([sortedArrayOfArticles count] == [currentArrayOfArticles count], @"Lost articles from currentArrayOfArticles during sort");
        self.currentArrayOfArticles = sortedArrayOfArticles;
    } @catch (NSException *exception) {
        os_log_error(VNA_LOG, "Exception caught: %{public}@", exception.reason);
        [preferences removeObjectForKey:MAPref_ArticleListSortOrders];
        [preferences removeObjectForKey:MAPref_SortColumn];
        preferences.articleSortDescriptors = nil;
        [self setSortColumnIdentifier:[preferences stringForKey:MAPref_SortColumn]];
    }
}

/* displayFirstUnread
 * Instructs the current article view to display the first unread article
 * in the database.
 */
-(void)displayFirstUnread
{
    // mark current article read
    Article * currentArticle = self.selectedArticle;
    if (currentArticle != nil && !currentArticle.isRead) {
        [self markReadByArray:@[currentArticle] readFlag:YES];
    }

    // If there are any unread articles then select the first one in the
    // first folder.
    if ([Database sharedManager].countOfUnread > 0) {
        // Get the first folder with unread articles.
        NSInteger firstFolderWithUnread = self.foldersTree.firstFolderWithUnread;
        if (firstFolderWithUnread == currentFolderId) {
            [self->mainArticleView selectFirstUnreadInFolder];
        } else {
            // Seed in order to select the first unread article.
            firstUnreadArticleRequired = YES;
            // Select the folder in the tree view.
            [self.foldersTree selectFolder:firstFolderWithUnread];
        }
    }
}

/* displayNextUnread
 * Instructs the current article view to display the next unread article
 * in the database.
 */
-(void)displayNextUnread
{
    Article * currentArticle = self.selectedArticle;
    BOOL currentIsUnread = currentArticle != nil && !currentArticle.isRead;

    // If there are any other unread articles then select the next one
    if ([Database sharedManager].countOfUnread > (currentIsUnread ? 1 : 0)) {
        // Search other articles in the same folder, starting from current position
        if (!mainArticleView.viewNextUnreadInFolder) {
            // If nothing found and smart folder, search if we have other fresh articles from same folder
            Folder * currentFolder = [[Database sharedManager] folderFromID:currentFolderId];
            if (currentFolder.type == VNAFolderTypeSmart || currentFolder.type == VNAFolderTypeTrash || currentFolder.type == VNAFolderTypeSearch) {
                if (!mainArticleView.selectFirstUnreadInFolder) {
                    [self displayNextFolderWithUnread];
                }
            } else {
                [self displayNextFolderWithUnread];
            }
        }
    }

    // Mark read the article we left, once the next one is selected: with an unread
    // filter it leaves the list, which must not shift the search for the next one.
    if (currentIsUnread) {
        [self markReadByArray:@[currentArticle] readFlag:YES];
    }
}

/* displayNextFolderWithUnread
 * Instructs the current article view to display the next folder with unread articles
 * in the database.
 */
-(void)displayNextFolderWithUnread
{
    NSInteger nextFolderWithUnread = [self.foldersTree nextFolderWithUnread:currentFolderId];
    if (nextFolderWithUnread != -1) {
        // Seed in order to select the first unread article.
        firstUnreadArticleRequired = YES;
        [self.foldersTree selectFolder:nextFolderWithUnread];
    }
}

/* displayFolder
 * This is called after notification of folder selection change
 * Call the current article view to display the specified folder if it
 * is different from the current one.
 */
-(void)displayFolder:(NSInteger)newFolderId
{
    // We don't filter when we switch folders.
    self.filterString = @"";

    if (currentFolderId != newFolderId && newFolderId != 0) {
        // Deselect all in current folder.
        // Otherwise, the new folder might attempt to preserve selection.
        // This can happen with smart folders, which have the same articles as other folders.
        [mainArticleView scrollToArticle:nil];

        currentFolderId = newFolderId;
        [self reloadArrayOfArticles];
    }
    [self setFilterBarPlaceholderStringForFolderID:newFolderId];
}

/* selectFolderAndArticle
 * Select a folder and select a specified article within the folder.
 */
-(void)selectFolderAndArticle:(NSInteger)folderId guid:(NSString *)guid
{
    // If we're in the right folder, select the article
    if (folderId == currentFolderId) {
        if (guid != nil) {
            [mainArticleView scrollToArticle:guid];
        }
    } else {
        // We seed guidOfArticleToSelect so that
        // after notification of folder selection change has been processed,
        // it will select the requisite article on our behalf.
        guidOfArticleToSelect = guid;
        [self.foldersTree selectFolder:folderId];
    }
}

/* reloadArrayOfArticles
 * Reload the folderArrayOfArticles from the current folder and applies the
 * current filter.
 */
-(void)reloadArrayOfArticles
{
    Folder *folder = [[Database sharedManager] folderFromID:currentFolderId];
    NSString *filterString = self.filterString;
    [folder setNonPersistedFlag:VNAFolderFlagUpdating];
    [[NSNotificationCenter defaultCenter] postNotificationName:MA_Notify_FoldersUpdated object:@(folder.itemId)];
    __block NSArray * articles;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSInteger requestedFolderId = self->currentFolderId;
        articles = [folder articlesWithFilter:filterString];
        dispatch_sync(dispatch_get_main_queue(), ^{
            [folder clearNonPersistedFlag:VNAFolderFlagUpdating];
            [[NSNotificationCenter defaultCenter] postNotificationName:MA_Notify_FoldersUpdated object:@(folder.itemId)];
            if (self->currentFolderId == requestedFolderId) {
                self.folderArrayOfArticles = articles;
                [self finishReloadArrayOfArticles];
            }
        });
    });

    Article *article = self.selectedArticle;
    // To verify later if selectedArticle has changed after reload started.
    if (articleToPreserve != nil && articleToPreserve != article) {
        if (article != nil && !article.isDeleted) {
            articleToPreserve = article;
        } else {
            articleToPreserve = nil;
        }
    }
} // reloadArrayOfArticles

-(void)finishReloadArrayOfArticles
{

    [self->mainArticleView refreshFolder:VNARefreshReapplyFilter];

    if (self->guidOfArticleToSelect != nil) {
        [self->mainArticleView scrollToArticle:self->guidOfArticleToSelect];
        self->guidOfArticleToSelect = nil;
    } else if (self->firstUnreadArticleRequired) {
        [self->mainArticleView selectFirstUnreadInFolder];
        self->firstUnreadArticleRequired = NO;
    }

    // Never leave the article list without a selection
    if (self.selectedArticle == nil) {
        [self->mainArticleView selectFirstUnreadInFolder];
    }

    // To avoid upsetting the current displayed article after a refresh,
    // we check to see if the selected article is the same
    // and if it has been updated
    Article *currentArticle = self.selectedArticle;
    if (currentArticle == articleToPreserve &&
        [[Preferences standardPreferences] boolForKey:MAPref_CheckForUpdatedArticles]
        && currentArticle.isRevised)
    {
        [[NSNotificationCenter defaultCenter] postNotificationName:MA_Notify_ArticleViewChange object:nil];
    }
} // finishReloadArrayOfArticles

/* refilterArrayOfArticles
 * Reapply the current filter to the article array.
 */
-(void)refilterArrayOfArticles
{
    self.currentArrayOfArticles = [self applyFilter:folderArrayOfArticles];
}

/* applyFilter
 * Apply the active filter to unfilteredArray and return the filtered array.
 * This is done here rather than in the folder management code for simplicity.
 */
-(NSArray<Article *> *)applyFilter:(NSArray<Article *> *)unfilteredArray
{
    NSMutableArray * filteredArray = [NSMutableArray arrayWithArray:unfilteredArray];

    NSString * guidOfArticleToPreserve = articleToPreserve.guid;

    NSInteger filterMode = [Preferences standardPreferences].filterMode;
    for (NSInteger index = filteredArray.count; index > 0; --index) {
        NSInteger tabIndex = index - 1;
        Article * article = filteredArray[tabIndex];
        if (guidOfArticleToPreserve != nil
            && article.folderId == articleToPreserve.folderId
            && [article.guid isEqualToString:guidOfArticleToPreserve]) {
            guidOfArticleToPreserve = nil;
        } else if ([self filterArticle:article usingMode:filterMode] == false) {
            [filteredArray removeObjectAtIndex:tabIndex];
        }
    }

    if (guidOfArticleToPreserve != nil) {
        [filteredArray addObject:articleToPreserve];
    }

    return [filteredArray copy];
}

/* markDeletedUndo
 * Undo handler to restore a series of deleted articles.
 */
-(void)markDeletedUndo:(id)anObject
{
    [self markDeletedByArray:(NSArray *)anObject deleteFlag:NO];
}

/* markUndeletedUndo
 * Undo handler to delete a series of articles.
 */
-(void)markUndeletedUndo:(id)anObject
{
    [self markDeletedByArray:(NSArray *)anObject deleteFlag:YES];
}

/* markDeletedByArray
 * Helper function. Takes as an input an array of articles and deletes or restores
 * the articles.
 */
-(void)markDeletedByArray:(NSArray *)articleArray deleteFlag:(BOOL)deleteFlag
{
    // Set up to undo this action
    NSUndoManager * undoManager = NSApp.mainWindow.undoManager;
    SEL markDeletedUndoAction = deleteFlag ? @selector(markDeletedUndo:) : @selector(markUndeletedUndo:);
    [undoManager registerUndoWithTarget:self selector:markDeletedUndoAction object:articleArray];
    [undoManager setActionName:NSLocalizedStringWithDefaultValue(@"delete.undoAction",
                                                                 nil,
                                                                 NSBundle.mainBundle,
                                                                 @"Delete",
                                                                 @"Name of an undo/redo action in the menu bar's Edit menu.")];

    // We will make a new copy of currentArrayOfArticles and folderArrayOfArticles with the selected articles removed.
    NSMutableArray * currentArrayCopy = [NSMutableArray arrayWithArray:currentArrayOfArticles];
    NSMutableArray * folderArrayCopy = [NSMutableArray arrayWithArray:folderArrayOfArticles];
    __block BOOL needReload = NO;

    NSString * guidToSelect = nil;

    // if we mark deleted, mark also read and unflagged
    if (deleteFlag) {
        [self innerMarkReadByRefsArray:articleArray readFlag:YES];
        [self innerMarkFlaggedByArray:articleArray flagged:NO];

        if ([currentArrayOfArticles firstObjectCommonWithArray:articleArray] != nil) {
            guidToSelect = [self articleToSelectAfterRemoving:articleArray fromArray:currentArrayOfArticles].guid;
            // Deselect all now, we will select article after refresh
            [mainArticleView scrollToArticle:nil];
        }
    }

    // Iterate over every selected article in the table and set the deleted
    // flag on the article while simultaneously removing it from our copies
    for (Article * theArticle in articleArray) {
        [[Database sharedManager] markArticleDeleted:theArticle.folderId guid:theArticle.guid isDeleted:deleteFlag];
        theArticle.deleted = deleteFlag;
        if (![currentArrayOfArticles containsObject:theArticle]) {
            needReload = YES;
        } else if (deleteFlag && (currentFolderId != [Database sharedManager].trashFolderId)) {
            [currentArrayCopy removeObject:theArticle];
            [folderArrayCopy removeObject:theArticle];
        } else if (!deleteFlag && (currentFolderId == [Database sharedManager].trashFolderId)) {
            [currentArrayCopy removeObject:theArticle];
            [folderArrayCopy removeObject:theArticle];
        } else {
            needReload = YES;
        }
    }

    self.currentArrayOfArticles = currentArrayCopy;
    self.folderArrayOfArticles = folderArrayCopy;
    if (needReload) {
        [self reloadArrayOfArticles];
    } else {
        [mainArticleView refreshFolder:VNARefreshRedrawList];
        if (currentArrayOfArticles.count > 0u) {
            if (guidToSelect != nil) {
                [mainArticleView scrollToArticle:guidToSelect];
            }
            [mainArticleView ensureSelectedArticle];
        } else {
            [NSApp.mainWindow makeFirstResponder:self.foldersTree.mainView];
        }
    }
}

/* deleteArticlesByArray
 * Physically delete all selected articles in the article list.
 */
-(void)deleteArticlesByArray:(NSArray *)articleArray
{
    // Make a new copy of currentArrayOfArticles and folderArrayOfArticles with the selected article removed.
    NSMutableArray * currentArrayCopy = [NSMutableArray arrayWithArray:currentArrayOfArticles];
    NSMutableArray * folderArrayCopy = [NSMutableArray arrayWithArray:folderArrayOfArticles];

    [self innerMarkReadByRefsArray:articleArray readFlag:YES];

    NSString * guidToSelect = nil;
    Article * firstArticle = articleArray.firstObject;
    // Should always be true
    if (firstArticle != nil) {
        // We want to select the next non-deleted article
        NSUInteger articleIndex = [currentArrayOfArticles indexOfObject:firstArticle];
        if (articleIndex != NSNotFound) {
            NSUInteger count = currentArrayOfArticles.count;
            for (NSUInteger i = articleIndex + 1; i < count; ++i) {
                Article * nextArticle = currentArrayOfArticles[i];
                if (![articleArray containsObject:nextArticle]) {
                    guidToSelect = nextArticle.guid;
                    break;
                }
            }

            // Otherwise, we want to select the previous article.
            if (guidToSelect == nil && articleIndex > 0) {
                Article * nextArticle = currentArrayOfArticles[articleIndex - 1];
                guidToSelect = nextArticle.guid;
            }

            // Deselect all now, we will select article after refresh
            [mainArticleView scrollToArticle:nil];
        }
    }

    // Iterate over every selected article in the table and remove it from
    // the database.
    for (Article * theArticle in articleArray) {
        if ([[Database sharedManager] deleteArticle:theArticle]) {
            theArticle.deleted = YES;
            [currentArrayCopy removeObject:theArticle];
            [folderArrayCopy removeObject:theArticle];
        }
    }
    self.currentArrayOfArticles = currentArrayCopy;
    self.folderArrayOfArticles = folderArrayCopy;
    [mainArticleView refreshFolder:VNARefreshRedrawList];

    // Ensure there's a valid selection
    if (currentArrayOfArticles.count > 0u) {
        if (guidToSelect != nil) {
            [mainArticleView scrollToArticle:guidToSelect];
        }
        [mainArticleView ensureSelectedArticle];
    } else {
        [NSApp.mainWindow makeFirstResponder:self.foldersTree.mainView];
    }
}

- (void)changeFiltering:(NSMenuItem *)sender
{
    NSInteger tag = sender.tag;
    Preferences.standardPreferences.filterMode = tag;
    if (tag == VNAFilterModeNone) {
        self.filterModeLabel = @"";
    } else {
        self.filterModeLabel = sender.title;
    }
}

/* markUnflagUndo
 * Undo handler to un-flag an array of articles.
 */
-(void)markUnflagUndo:(id)anObject
{
    [self markFlaggedByArray:(NSArray *)anObject flagged:NO];
}

/* markFlagUndo
 * Undo handler to flag an array of articles.
 */
-(void)markFlagUndo:(id)anObject
{
    [self markFlaggedByArray:(NSArray *)anObject flagged:YES];
}

/* markFlaggedByArray
 * Mark the specified articles in articleArray as flagged.
 */
-(void)markFlaggedByArray:(NSArray *)articleArray flagged:(BOOL)flagged
{
    // Set up to undo this action
    NSUndoManager * undoManager = NSApp.mainWindow.undoManager;
    SEL markFlagUndoAction = flagged ? @selector(markUnflagUndo:) : @selector(markFlagUndo:);
    [undoManager registerUndoWithTarget:self selector:markFlagUndoAction object:articleArray];
    [undoManager setActionName:NSLocalizedString(@"Flag", nil)];

    [self innerMarkFlaggedByArray:articleArray flagged:flagged];
    [self refreshAfterChangingArticles:articleArray];
}

/* innerMarkFlaggedByArray
 * Marks all articles in the specified array flagged or unflagged.
 */
-(void)innerMarkFlaggedByArray:(NSArray *)articleArray flagged:(BOOL)flagged
{
    for (Article * theArticle in articleArray) {
        [[Database sharedManager] markArticleFlagged:theArticle.folderId
                                                guid:theArticle.guid
                                           isFlagged:flagged];
        theArticle.flagged = flagged;
    }
}

/* markUnreadUndo
 * Undo handler to mark an array of articles unread.
 */
-(void)markUnreadUndo:(id)anObject
{
    [self markAllReadByReferencesArray:(NSArray *)anObject readFlag:NO];
}

/* markReadUndo
 * Undo handler to mark an array of articles read.
 */
-(void)markReadUndo:(id)anObject
{
    [self markAllReadByReferencesArray:(NSArray *)anObject readFlag:YES];
}

/* markReadByArray
 * Helper function. Takes as an input an array of articles and marks those articles read or unread.
 */
-(void)markReadByArray:(NSArray *)articleArray readFlag:(BOOL)readFlag
{
    [self registerMarkReadUndo:articleArray readFlag:readFlag];
    [self innerMarkReadByArray:articleArray readFlag:readFlag];
    [self refreshAfterChangingArticles:articleArray];
}

/* markArticleReadWhileReading
 * Mark read the article being read, after the read delay: unlike an article the
 * user marks, it stays in the list while it is selected.
 */
-(void)markArticleReadWhileReading:(Article *)article
{
    [self registerMarkReadUndo:@[article] readFlag:YES];
    [self innerMarkReadByArray:@[article] readFlag:YES];
    articleToPreserve = article;
    [self refreshAfterChangingArticles:@[]];
}

/* registerMarkReadUndo
 * Set up to undo marking the articles read or unread.
 */
-(void)registerMarkReadUndo:(NSArray *)articleArray readFlag:(BOOL)readFlag
{
    NSUndoManager * undoManager = NSApp.mainWindow.undoManager;
    SEL markReadUndoAction = readFlag ? @selector(markUnreadUndo:) : @selector(markReadUndo:);
    [undoManager registerUndoWithTarget:self selector:markReadUndoAction object:articleArray];
    [undoManager setActionName:NSLocalizedStringWithDefaultValue(@"markRead.undoAction",
                                                                 nil,
                                                                 NSBundle.mainBundle,
                                                                 @"Mark Read",
                                                                 @"Name of an undo/redo action in the menu bar's Edit menu.")];
}

/* refreshAfterChangingArticles
 * Articles changed state (read, flagged): reapply the filter, as they may no longer
 * belong in the list. The changed items are articles or article references. The
 * article kept for the reader (articleToPreserve) is kept only while it is selected
 * and not changed by the user. When the selected article leaves the list, the next
 * remaining one is selected, as after a deletion.
 */
-(void)refreshAfterChangingArticles:(NSArray *)changedItems
{
    Article * selectedArticle = self.selectedArticle;
    if (articleToPreserve != nil
        && (articleToPreserve != selectedArticle
            || [[self keysOfItems:changedItems] containsObject:[self keyOfItem:articleToPreserve]])) {
        articleToPreserve = nil;
    }

    NSArray<Article *> * previousArticles = currentArrayOfArticles;
    [mainArticleView refreshFolder:VNARefreshReapplyFilter];

    if (selectedArticle != nil && ![currentArrayOfArticles containsObject:selectedArticle]) {
        NSMutableArray<Article *> * removedArticles = [previousArticles mutableCopy];
        [removedArticles removeObjectsInArray:currentArrayOfArticles];
        Article * articleToSelect = [self articleToSelectAfterRemoving:removedArticles fromArray:previousArticles];
        [mainArticleView scrollToArticle:articleToSelect.guid];
        [mainArticleView ensureSelectedArticle];
    }
}

/* keyOfItem
 * A key designating an article, from the article or an article reference.
 */
-(NSString *)keyOfItem:(id)item
{
    return [NSString stringWithFormat:@"%ld/%@", (long)[item folderId], [item guid]];
}

/* keysOfItems
 * The keys of articles or article references, to find them in another array.
 */
-(NSSet<NSString *> *)keysOfItems:(NSArray *)items
{
    NSMutableSet<NSString *> * keys = [NSMutableSet setWithCapacity:items.count];
    for (id item in items) {
        [keys addObject:[self keyOfItem:item]];
    }
    return keys;
}

/* articleToSelectAfterRemoving
 * The article to select when the removed articles leave the list: the first
 * remaining one after the first removed, or else the nearest remaining one before.
 */
-(Article *)articleToSelectAfterRemoving:(NSArray<Article *> *)removedArticles fromArray:(NSArray<Article *> *)articles
{
    NSUInteger firstIndex = [articles indexOfObjectPassingTest:^BOOL(Article * article, NSUInteger index, BOOL * stop) {
        return [removedArticles containsObject:article];
    }];
    if (firstIndex == NSNotFound) {
        return nil;
    }
    for (NSUInteger index = firstIndex + 1; index < articles.count; ++index) {
        if (![removedArticles containsObject:articles[index]]) {
            return articles[index];
        }
    }
    for (NSUInteger index = firstIndex; index > 0; --index) {
        if (![removedArticles containsObject:articles[index - 1]]) {
            return articles[index - 1];
        }
    }
    return nil;
}

/* innerMarkReadByArray
 * Marks all articles in the specified array read or unread.
 */
-(void)innerMarkReadByArray:(NSArray *)articleArray readFlag:(BOOL)readFlag
{
    for (Article * theArticle in articleArray) {
        NSInteger folderId = theArticle.folderId;
        if (theArticle.isRead != readFlag) {
            [[Database sharedManager] markArticleRead:folderId guid:theArticle.guid isRead:readFlag];
            theArticle.read = readFlag;
        }
    }
}

/* innerMarkReadByRefsArray
 * Marks all articles in the specified references array read or unread.
 */
-(void)innerMarkReadByRefsArray:(NSArray *)articleArray readFlag:(BOOL)readFlag
{
    Database * db = [Database sharedManager];

    for (ArticleReference * articleRef in articleArray) {
        NSInteger folderId = articleRef.folderId;
        Folder * folder = [db folderFromID:folderId];
        Article * article = [folder articleFromGuid:articleRef.guid];
        [db markArticleRead:folderId guid:articleRef.guid isRead:readFlag];
        article.read = readFlag;
    }
}

/* markAllReadUndo
 * Undo the most recent Mark All Read.
 */
-(void)markAllReadUndo:(id)anObject
{
    [self markAllReadByReferencesArray:(NSArray *)anObject readFlag:NO];
}

/* markAllReadRedo
 * Redo the most recent Mark All Read.
 */
-(void)markAllReadRedo:(id)anObject
{
    [self markAllReadByReferencesArray:(NSArray *)anObject readFlag:YES];
}

/* markAllFoldersReadByArray
 * Given an array of folders, mark all the articles in those folders as read.
 */
-(void)markAllFoldersReadByArray:(NSArray *)folderArray
{
    NSArray * refArray = [self wrappedMarkAllFoldersReadInArray:folderArray];
    if (refArray != nil && refArray.count > 0) {
        NSUndoManager * undoManager = NSApp.mainWindow.undoManager;
        [undoManager registerUndoWithTarget:self selector:@selector(markAllReadUndo:) object:refArray];
        [undoManager setActionName:NSLocalizedString(@"Mark All Read", nil)];
    }

    [self refreshAfterChangingArticles:refArray];
}

/* wrappedMarkAllFoldersReadInArray
 * Given an array of folders, mark all the articles in those folders as read and
 * return a reference array listing all the articles that were actually marked.
 */
-(NSArray<ArticleReference *> *)wrappedMarkAllFoldersReadInArray:(NSArray *)folderArray
{
    NSMutableArray * refArray = [NSMutableArray array];

    for (Folder * folder in folderArray) {
        NSInteger folderId = folder.itemId;
        if (folder.type == VNAFolderTypeGroup) {
            [refArray addObjectsFromArray:[self wrappedMarkAllFoldersReadInArray:[[Database sharedManager] arrayOfFolders:folderId]]];
        } else if (folder.type == VNAFolderTypeRSS) {
            [refArray addObjectsFromArray:[folder arrayOfUnreadArticlesRefs]];
            [[Database sharedManager] markFolderRead:folderId];
        } else {
            // For smart folders, we only mark read articles which should be visible with current filter.
            // We also need to be careful to mark articles read, both in their original folders and in current view
            NSString *filterString = self.filterString;
            NSArray * articleArray = [self applyFilter:[folder articlesWithFilter:filterString]];
            [self innerMarkReadByArray:articleArray readFlag:YES];
            for (id article in articleArray) {
                [refArray addObject:[ArticleReference makeReference:(Article *)article]];
            }
            for (Article * visibleArticle in currentArrayOfArticles) {
                ArticleReference *reference = [ArticleReference makeReference:visibleArticle];
                if ([refArray containsObject:reference]) {
                    visibleArticle.read = YES;
                }
            }
        }
    }
    return [refArray copy];
}

/* markAllReadByReferencesArray
 * Given an array of references, mark all those articles read or unread.
 */
-(void)markAllReadByReferencesArray:(NSArray *)refArray readFlag:(BOOL)readFlag
{
    Database * dbManager = [Database sharedManager];

    // Set up to undo or redo this action
    NSUndoManager * undoManager = NSApp.mainWindow.undoManager;
    SEL markAllReadUndoAction = readFlag ? @selector(markAllReadUndo:) : @selector(markAllReadRedo:);
    [undoManager registerUndoWithTarget:self selector:markAllReadUndoAction object:refArray];
    [undoManager setActionName:NSLocalizedString(@"Mark All Read", nil)];

    for (ArticleReference *ref in refArray) {
        NSInteger folderId = ref.folderId;
        NSString * theGuid = ref.guid;
        Folder * folder = [dbManager folderFromID:folderId];
        Article * article = [folder articleFromGuid:theGuid];
        [dbManager markArticleRead:folderId guid:theGuid isRead:readFlag];
        article.read = readFlag;
    }

    // Refresh current view, which might involve some smart folder. The whole folder
    // array is updated, not only the visible articles: an article the filter took
    // out of the list (marked read with the unread filter) must come back on undo.
    NSSet<NSString *> * keys = [self keysOfItems:refArray];
    for (Article * folderArticle in folderArrayOfArticles) {
        if ([keys containsObject:[self keyOfItem:folderArticle]]) {
            folderArticle.read = readFlag;
        }
    }
    [self refreshAfterChangingArticles:refArray];
}

/* addBacktrack
 * Add the specified article to the backtrack queue. The folder is taken from
 * the controller's current folder index.
 */
-(void)addBacktrack:(NSString *)guid
{
    if (!isBacktracking) {
        [backtrackArray addToQueue:currentFolderId guid:guid];
    }
}

/* goForward
 * Move forward through the backtrack queue.
 */
- (IBAction)goForward:(nullable id)sender
{
    NSInteger folderId;
    NSString * guid;

    if ([backtrackArray nextItemAtQueue:&folderId guidPointer:&guid]) {
        isBacktracking = YES;
        [self selectFolderAndArticle:folderId guid:guid];
        isBacktracking = NO;
    }
}

/* goBack
 * Move backward through the backtrack queue.
 */
- (IBAction)goBack:(nullable id)sender
{
    NSInteger folderId;
    NSString * guid;

    if ([backtrackArray previousItemAtQueue:&folderId guidPointer:&guid]) {
        isBacktracking = YES;
        [self selectFolderAndArticle:folderId guid:guid];
        isBacktracking = NO;
    }
}

/* canGoForward
 * Return TRUE if we can go forward in the backtrack queue.
 */
-(BOOL)canGoForward
{
    return !backtrackArray.atEndOfQueue;
}

/* canGoBack
 * Return TRUE if we can go backward in the backtrack queue.
 */
-(BOOL)canGoBack
{
    return !backtrackArray.atStartOfQueue;
}

/* toggleFieldVisibility
 * Show or hide a field in the article rows.
 */
- (IBAction)toggleFieldVisibility:(NSMenuItem *)sender
{
    if ([sender.representedObject isKindOfClass:[Field class]]) {
        Field *field = sender.representedObject;
        field.visible = !field.isVisible;
        [self.articleListView updateVisibleFields];
        [self.articleListView saveTableSettings];
    }
}

/* changeSortColumn
 * Handle the user picking a sort column item from the Sort By submenu
 */
- (IBAction)changeSortColumn:(NSMenuItem *)sender
{
    if ([sender.representedObject isKindOfClass:[Field class]]) {
        Field *field = sender.representedObject;
        [self sortByIdentifier:field.name];
    }
}

/* doSortDirection
 * Handle the user picking ascending or descending from the Sort By submenu
 */
- (IBAction)changeSortDirection:(NSMenuItem *)sender
{
    if ([sender.representedObject isKindOfClass:[NSNumber class]]) {
        NSNumber *sortAscending = sender.representedObject;
        [self sortAscending:sortAscending.boolValue];
    }
}

/* previewPaneBottom
 * Put the preview pane below the article list
 */
- (IBAction)previewPaneBottom:(id)sender
{
    [self setLayout:VNALayoutPreviewBottom];
    [self.mainArticleView refreshFolder:VNARefreshRedrawList];
}

/* previewPaneRight
 * Put the preview pane to the right of the article list
 */
- (IBAction)previewPaneRight:(id)sender
{
    [self setLayout:VNALayoutPreviewRight];
    [self.mainArticleView refreshFolder:VNARefreshRedrawList];
}

/* markAsRead
 * Mark read the selected articles
 */
- (IBAction)markAsRead:(nullable id)sender
{
    Article *article = self.selectedArticle;
    if (article && !Database.sharedManager.readOnly) {
        [self markReadByArray:self.markedArticleRange readFlag:YES];
    }
}

/* markAsUnread
 * Mark unread the selected articles
 */
- (IBAction)markAsUnread:(nullable id)sender
{
    Article *article = self.selectedArticle;
    if (article && !Database.sharedManager.readOnly) {
        [self markReadByArray:self.markedArticleRange readFlag:NO];
    }
}

/* toggleRead
 * Toggle the read/unread state of the selected articles,
 * based on the state of the first selected article.
 */
- (IBAction)toggleRead:(nullable id)sender
{
    Article *article = self.selectedArticle;
    if (article && !Database.sharedManager.readOnly) {
        [self markReadByArray:self.markedArticleRange readFlag:!article.isRead];
    }
}

/* toggleFlag
 * Toggle the flagged/unflagged state of the selected article
 */
- (IBAction)toggleFlag:(nullable id)sender
{
    Article *article = self.selectedArticle;
    if (article && !Database.sharedManager.readOnly) {
        [self markFlaggedByArray:self.markedArticleRange
                         flagged:!article.isFlagged];
    }
}

/* downloadEnclosure
 * Downloads the enclosures of the currently selected articles
 */
- (IBAction)downloadEnclosure:(nullable id)sender
{
    for (Article *article in self.markedArticleRange) {
        if (article.hasEnclosure) {
            [DownloadManager.sharedInstance downloadFileFromURL:article.enclosure];
        }
    }
}

/* delete
 * Delete the current article. If we're in the Trash folder, this represents a permanent
 * delete. Otherwise we just move the article to the trash folder.
 */
- (IBAction)delete:(nullable id)sender
{
    Database *database = Database.sharedManager;
    if (!self.selectedArticle || database.readOnly) {
        return;
    }
    Folder *folder = [database folderFromID:self.currentFolderId];
    if (folder.type != VNAFolderTypeTrash) {
        [self markDeletedByArray:self.markedArticleRange deleteFlag:YES];
    } else {
        NSAlert *alert = [[NSAlert alloc] init];
        alert.messageText = NSLocalizedString(@"Are you sure you want to permanently delete the selected articles?", nil);
        alert.informativeText = NSLocalizedString(@"This operation cannot be undone.", nil);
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
        [alert beginSheetModalForWindow:self.view.window
                      completionHandler:^(NSModalResponse returnCode) {
            if (returnCode == NSAlertFirstButtonReturn) {
                [self deleteArticlesByArray:self.markedArticleRange];

                // Blow away the undo stack here since undo actions may refer to
                // articles that have been deleted. This is a bit of a cop-out but
                // it's the easiest approach for now.
                [self.view.window.undoManager removeAllActions];
            }
        }];
    }
}

/* restore
 * Restore a message in the Trash folder back to where it came from.
 */
- (IBAction)restore:(nullable id)sender
{
    Database *database = Database.sharedManager;
    Folder *folder = [database folderFromID:self.currentFolderId];
    if (folder.type == VNAFolderTypeTrash && self.selectedArticle && !database.readOnly) {
        [self markDeletedByArray:self.markedArticleRange deleteFlag:NO];
        [self.view.window.undoManager removeAllActions];
    }
}

/* handleArticleListStateChange
* Called if a folder content has changed
* but we don't need to add new articles
*/
-(void)handleArticleListStateChange:(NSNotification *)nc
{
    NSInteger folderId = ((NSNumber *)nc.object).integerValue;
    Folder * currentFolder = [[Database sharedManager] folderFromID:currentFolderId];
    if ((folderId == currentFolderId) || (currentFolder.type != VNAFolderTypeRSS)) {
        [mainArticleView refreshFolder:VNARefreshRedrawList];
    }
}

/* handleArticleListContentChange
 * called after a refresh
 * or any other event which may have added a removed an article
 * to the current folder
 */
-(void)handleArticleListContentChange:(NSNotification *)note
{
    NSInteger folderId = ((NSNumber *)note.object).integerValue;
    Folder * currentFolder = [[Database sharedManager] folderFromID:currentFolderId];
    if ((folderId == currentFolderId) || (currentFolder.type != VNAFolderTypeRSS)) {
        // With automatic refresh and automatic mark read,
        // the article you're current reading can disappear.
        // For example, if you're reading in the Unread Articles smart folder.
        // So make sure we keep this article around.
        articleToPreserve = self.selectedArticle;
        [self reloadArrayOfArticles];
    }
}

- (void)folderNameChanged:(NSNotification *)notification
{
    NSNumber *folderID = notification.object;
    [self setFilterBarPlaceholderStringForFolderID:folderID.integerValue];
}

// MARK: Filter article

- (NSString *)filterString
{
    return self.filterBarViewController.filterString;
}

- (void)setFilterString:(NSString *)filterString
{
    self.filterBarViewController.filterString = filterString;
}

- (void)setFilterBarPlaceholderStringForFolderID:(NSInteger)folderID
{
    NSInteger currentFolderID = self.currentFolderId;
    if (folderID != currentFolderID) {
        return;
    }

    NSString *placeholderString = @"";
    if (currentFolderID >= 0) {
        Folder *folder = [Database.sharedManager folderFromID:currentFolderID];
        placeholderString = [NSString stringWithFormat:NSLocalizedString(@"Filter in %@", nil),
                                                       folder.name];
    }
    self.filterBarViewController.placeholderFilterString = placeholderString;
}

/* toggleFilterBar
 * Toggle the filter bar on/off.
 */
- (IBAction)toggleFilterBar:(id)sender
{
    BOOL isVisible = self.filterBarViewController.isVisible;
    [self setFilterBarState:!isVisible withAnimation:YES];
    Preferences.standardPreferences.showFilterBar = !isVisible;
}

- (IBAction)hideFilterBar:(id)sender
{
    [self setFilterBarState:NO withAnimation:YES];
    Preferences.standardPreferences.showFilterBar = NO;
}

- (void)searchUsingFilterField:(NSSearchField *)searchField
{
    self.filterString = searchField ? searchField.stringValue : @"";
    [self.mainArticleView performFindPanelAction:NSFindPanelActionNext];
}

/* setFilterBarState
 * Show or hide the filter bar. The withAnimation flag specifies whether or not we do the
 * animated show/hide. It should be set to NO for actions that are not user initiated as
 * otherwise the background rendering of the control can cause complications.
 */
- (void)setFilterBarState:(BOOL)showFilterBar withAnimation:(BOOL)doAnimate
{
    VNAFilterBarViewController *filterBarViewController = self.filterBarViewController;
    BOOL isFilterVisible = filterBarViewController.isVisible;
    if (showFilterBar && !isFilterVisible) {
        filterBarViewController.filterMode = Preferences.standardPreferences.filterMode;
        filterBarViewController.visible = YES;

        // Hook up the Tab ordering so Tab from the search field goes to the
        // article view.
        self.foldersTree.mainView.nextKeyView = filterBarViewController.view;
        filterBarViewController.nextKeyView = self.mainArticleView.mainView;

        // Set focus only if this was user initiated
        if (doAnimate) {
            [filterBarViewController beginInteraction];
        }
    } else if (!showFilterBar && isFilterVisible) {
        filterBarViewController.visible = NO;

        // Fix up the tab ordering
        self.foldersTree.mainView.nextKeyView = self.mainArticleView.mainView;

        if (doAnimate) {
            // Clear the filter, otherwise we end up with no way remove it!
            [self searchUsingFilterField:nil];

            // If the focus was originally on the filter bar then we should
            // move it to the message list
            if ([self.view.window.firstResponder isEqual:self.view.window]) {
                [self.view.window makeFirstResponder:self.mainArticleView.mainView];
            }
        }
    }
}

- (BOOL)filterArticle:(Article *)article usingMode:(NSInteger)filterMode {
    switch (filterMode) {
        case VNAFilterModeUnread:
            return !article.isRead;
        case VNAFilterModeLastRefresh: {
            return article.status == ArticleStatusNew || article.status == ArticleStatusUpdated;
        }
        case VNAFilterModeToday:
            return [NSCalendar.currentCalendar isDateInToday:article.lastUpdate];
        case VNAFilterModeTime48h: {
            NSDate *twoDaysAgo = [NSCalendar.currentCalendar dateByAddingUnit:NSCalendarUnitDay
                                                                        value:-2
                                                                       toDate:[NSDate date]
                                                                      options:0];
            return [article.lastUpdate compare:twoDaysAgo] != NSOrderedAscending;
        }
        case VNAFilterModeFlagged:
            return article.isFlagged;
        case VNAFilterModeUnreadOrFlagged:
            return (!article.isRead || article.isFlagged);
        default:
            return true;
    }
}

// MARK: Key-value observation

- (void)observeValueForKeyPath:(NSString *)keyPath
                      ofObject:(id)object
                        change:(NSDictionary<NSKeyValueChangeKey,id> *)change
                       context:(void *)context
{
    if (context != VNAArticleControllerObserverContext) {
        [super observeValueForKeyPath:keyPath
                             ofObject:object
                               change:change
                              context:context];
        return;
    }

    if ([keyPath isEqualToString:MAPref_FilterMode]) {
        NSNumber *filter = change[NSKeyValueChangeNewKey];
        self.filterBarViewController.filterMode = filter.integerValue;
        // Update the list of articles when the user changes the filter.
        @synchronized(mainArticleView) {
            [mainArticleView refreshFolder:VNARefreshReapplyFilter];
        }
    } else if ([keyPath isEqualToString:MAPref_ShowFilterBar]) {
        NSNumber *showFilterBar = change[NSKeyValueChangeNewKey];
        [self setFilterBarState:showFilterBar.boolValue withAnimation:YES];
    }
}

// MARK: NSMenuItemValidation

- (BOOL)validateMenuItem:(NSMenuItem *)menuItem
{
    SEL action = menuItem.action;
    if (action == @selector(toggleFieldVisibility:)) {
        Field *field = menuItem.representedObject;
        menuItem.state = field.isVisible ? NSControlStateValueOn : NSControlStateValueOff;
        return [mainArticleView isEqual:self.articleListView];
    } else if (action == @selector(changeSortColumn:)) {
        Field *field = menuItem.representedObject;
        if ([field.name isEqualToString:self.sortColumnIdentifier]) {
            menuItem.state = NSControlStateValueOn;
        } else {
            menuItem.state = NSControlStateValueOff;
        }
        return YES;
    } else if (action == @selector(changeSortDirection:)) {
        NSNumber *sortAscending = menuItem.representedObject;
        if (sortAscending.boolValue == self.sortIsAscending) {
            menuItem.state = NSControlStateValueOn;
        } else {
            menuItem.state = NSControlStateValueOff;
        }
        return YES;
    } else if (action == @selector(previewPaneBottom:)) {
        VNALayout layout = Preferences.standardPreferences.layout;
        menuItem.state = (layout == VNALayoutPreviewBottom) ? NSControlStateValueOn : NSControlStateValueOff;
        return YES;
    } else if (action == @selector(previewPaneRight:)) {
        VNALayout layout = Preferences.standardPreferences.layout;
        menuItem.state = (layout == VNALayoutPreviewRight) ? NSControlStateValueOn : NSControlStateValueOff;
        return YES;
    } else if (action == @selector(changeFiltering:)) {
        VNAFilterMode filterMode = Preferences.standardPreferences.filterMode;
        menuItem.state = (menuItem.tag == filterMode) ? NSControlStateValueOn : NSControlStateValueOff;
        return YES;
    } else if (action == @selector(toggleFilterBar:)) {
        if (self.filterBarViewController.isVisible) {
            menuItem.title = NSLocalizedString(@"Hide Filter Bar", nil);
        } else {
            menuItem.title = NSLocalizedString(@"Show Filter Bar", nil);
        }
        return YES;
    } else if (action == @selector(goBack:)) {
        return self.canGoBack;
    } else if (action == @selector(goForward:)) {
        return self.canGoForward;
    } else if (action == @selector(toggleFlag:)) {
        Article *selectedArticle = self.selectedArticle;
        if (selectedArticle) {
            if (selectedArticle.isFlagged) {
                menuItem.title = NSLocalizedString(@"Mark Unflagged", nil);
            } else {
                menuItem.title = NSLocalizedString(@"Mark Flagged", nil);
            }
            return !Database.sharedManager.readOnly;
        }
        return NO;
    } else if (action == @selector(toggleRead:)) {
        Article *selectedArticle = self.selectedArticle;
        if (selectedArticle) {
            if (selectedArticle.isRead) {
                menuItem.title = NSLocalizedString(@"Mark Unread", nil);
            } else {
                menuItem.title = NSLocalizedStringWithDefaultValue(@"markRead.menuItem", nil, NSBundle.mainBundle, @"Mark Read", @"Title of a menu item");
            }
            return !Database.sharedManager.readOnly;
        }
        return NO;
    } else if (action == @selector(markAsRead:)) {
        return self.selectedArticle && !Database.sharedManager.readOnly;
    } else if (action == @selector(markAsUnread:)) {
        return self.selectedArticle && !Database.sharedManager.readOnly;
    } else if (action == @selector(delete:)) {
        return self.selectedArticle && !Database.sharedManager.readOnly;
    } else if (action == @selector(restore:)) {
        Database *database = Database.sharedManager;
        Folder *folder = [database folderFromID:self.foldersTree.actualSelection];
        return folder.type == VNAFolderTypeTrash && self.selectedArticle && !database.readOnly;
    } else if (action == @selector(downloadEnclosure:)) {
        if (self.markedArticleRange.count > 1) {
            menuItem.title = NSLocalizedString(@"Download Enclosures", @"Title of a menu item");
        } else {
            menuItem.title = NSLocalizedString(@"Download Enclosure", @"Title of a menu item");
        }
        return self.selectedArticle.hasEnclosure;
    }
    os_log_debug(VNA_LOG, "Unhandled menu-item validation for menu item %@", menuItem);
    return NO;
}

// MARK: - NSToolbarItemValidation

- (BOOL)validateToolbarItem:(NSToolbarItem *)item
{
    SEL action = item.action;
    if (action == @selector(goBack:)) {
        return self.canGoBack;
    } else if (action == @selector(toggleRead:)) {
        return self.selectedArticle && !Database.sharedManager.readOnly;
    } else if (item.action == @selector(delete:)) {
        return self.selectedArticle && !Database.sharedManager.readOnly;
    }
    return NO;
}

- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
    NSUserDefaults *userDefaults = NSUserDefaults.standardUserDefaults;
    [userDefaults removeObserver:self
                      forKeyPath:MAPref_FilterMode
                         context:VNAArticleControllerObserverContext];
    [userDefaults removeObserver:self
                      forKeyPath:MAPref_ShowFilterBar
                         context:VNAArticleControllerObserverContext];
}

@end
