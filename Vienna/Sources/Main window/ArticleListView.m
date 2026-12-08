//
//  ArticleListView.m
//  Vienna
//
//  Created by Steve on 8/27/05.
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

// The article list, with the article preview below it (horizontal layout) or beside it (vertical layout)

#import "ArticleListView.h"
#import "Preferences.h"
#import "Constants.h"
#import "DateFormatterExtension.h"
#import "ArticleController.h"
#import "StringExtensions.h"
#import "HelperFunctions.h"
#import "Field.h"
#import "Article.h"
#import "Folder.h"
#import "EnclosureView.h"
#import "Database.h"
#import "Vienna-Swift.h"
#import "AppController.h"
#import "FilterBarViewController.h"
#import "VNAArticleCellView.h"

// Shared defaults key
NSString * const MAPref_ShowEnclosureBar = @"ShowEnclosureBar";

static CGFloat const VNAMinimumArticleListViewHeight = 160.0;
static CGFloat const VNAMinimumArticleListViewWidth = 200.0;

static void *VNAArticleListViewObserverContext = &VNAArticleListViewObserverContext;

static NSUserInterfaceItemIdentifier const VNAArticleCellViewIdentifier = @"ArticleCell";

@interface ArticleListView () <CustomWKHoverUIDelegate>

@property (weak, nonatomic) IBOutlet NSStackView *contentStackView;
@property (nonatomic) IBOutlet EnclosureView *enclosureView;

-(void)initTableView;
-(void)setTableViewFont;
-(void)handleReadingPaneChange:(NSNotification *)notification;
-(BOOL)viewNextUnreadInCurrentFolder:(NSInteger)currentRow;
-(void)markCurrentRead:(NSTimer *)aTimer;
-(void)refreshImmediatelyArticleAtCurrentRow;
-(void)refreshArticleAtCurrentRow;
-(void)makeRowSelectedAndVisible:(NSInteger)rowIndex;
-(void)setOrientation:(NSInteger)newLayout;
-(void)updateArticleListRowHeight;

@property NSView *articleTextView;
@property (nonatomic) OverlayStatusBar *statusBar;

@end

@implementation ArticleListView {
    IBOutlet MessageListView *articleList;
    WebKitArticleView *articleText;
    IBOutlet NSSplitView *splitView2;

    BOOL isAppInitialising;
    BOOL blockSelectionHandler;

    NSTimer *markReadTimer;
    NSFont *articleListFont;
    NSFont *articleListTitleFont;
}

@synthesize filterBarViewController = _filterBarViewController;

- (nullable instancetype)initWithCoder:(NSCoder *)coder
{
    self = [super initWithCoder:coder];
    if (self) {
        blockSelectionHandler = NO;
        markReadTimer = nil;
        _filterBarViewController = [VNAFilterBarViewController instantiateFromNib];
    }
    return self;
}

/* initialiseArticleView
 * Do the things to initialise the article view from the database. This is the
 * only point during initialisation where the database is guaranteed to be
 * ready for use.
 */
-(void)initialiseArticleView
{
    NSNotificationCenter *notificationCenter = NSNotificationCenter.defaultCenter;
    [notificationCenter addObserver:self
                           selector:@selector(handleArticleListFontChange:)
                               name:MA_Notify_ArticleListFontChange
                             object:nil];
    [notificationCenter addObserver:self
                           selector:@selector(handleReadingPaneChange:)
                               name:MA_Notify_ReadingPaneChange
                             object:nil];
    [notificationCenter addObserver:self
                           selector:@selector(handleTextSizeChange:)
                               name:MA_Notify_TextSizeChange
                             object:nil];
    [notificationCenter addObserver:self
                           selector:@selector(handleRefreshArticle:)
                               name:MA_Notify_ArticleViewChange
                             object:nil];

    articleText = [[WebKitArticleView alloc] initWithFrame:NSZeroRect];
    articleText.hoverUiDelegate = self;
    self.articleTextView = articleText;

    [self.contentStackView addView:self.articleTextView inGravity:NSStackViewGravityTop];

    Preferences * prefs = [Preferences standardPreferences];

    // Mark the start of the init phase
    isAppInitialising = YES;

    articleText.listView = self;

    NSScrollView *articleListScrollView = articleList.enclosingScrollView;
    self.filterBarViewController.filterBarContainer = articleListScrollView;

    // Set the reading pane orientation
    [self setOrientation:prefs.layout];

    // Initialise the article list view
    [self initTableView];

    // Make sure we skip the column filter button in the Tab order
    articleList.nextKeyView = self.articleTextView;

    // Done initialising
    isAppInitialising = NO;

    NSUserDefaults *userDefaults = NSUserDefaults.standardUserDefaults;
    [userDefaults addObserver:self
                   forKeyPath:MAPref_ShowStatusBar
                      options:NSKeyValueObservingOptionInitial
                      context:VNAArticleListViewObserverContext];
    [userDefaults addObserver:self
                   forKeyPath:MAPref_ShowEnclosureBar
                      options:NSKeyValueObservingOptionNew
                      context:VNAArticleListViewObserverContext];
    [userDefaults addObserver:self
                   forKeyPath:MAPref_ShowUnreadArticlesInBold
                      options:0
                      context:VNAArticleListViewObserverContext];
    [userDefaults addObserver:self
                   forKeyPath:MAPref_AlternateArticleListRowColors
                      options:NSKeyValueObservingOptionInitial
                      context:VNAArticleListViewObserverContext];
}

/* initTableView
 * Do all the initialization for the article list table view control
 */
-(void)initTableView
{
    Preferences * prefs = [Preferences standardPreferences];

    // Variable initialization here
    articleListFont = nil;
    articleListTitleFont = nil;

    // Show the fields saved as shown in the list; until there are any,
    // the fields keep their default visibility
    NSArray * shownFields = [prefs arrayForKey:MAPref_ArticleListFields];
    if (shownFields != nil) {
        for (Field * field in Database.sharedManager.fields) {
            field.visible = [shownFields containsObject:field.name];
        }
    }

    // Set the default fonts
    [self setTableViewFont];

    // A single column, as wide as the list, holds one article row
    NSTableColumn * column = [[NSTableColumn alloc] initWithIdentifier:VNAArticleCellViewIdentifier];
    column.resizingMask = NSTableColumnAutoresizingMask;
    [articleList addTableColumn:column];
    articleList.headerView = nil;
    [articleList sizeLastColumnToFit];

    NSMenu *articleListMenu = [[NSMenu alloc] init];

    [articleListMenu addItemWithTitle:NSLocalizedStringWithDefaultValue(@"markRead.menuItem",
                                                                        nil,
                                                                        NSBundle.mainBundle,
                                                                        @"Mark Read",
                                                                        @"Title of a menu item")
                               action:@selector(toggleRead:)
                        keyEquivalent:@""];
    [articleListMenu addItemWithTitle:NSLocalizedString(@"Mark Flagged", @"Title of a menu item")
                               action:@selector(toggleFlag:)
                        keyEquivalent:@""];
    [articleListMenu addItemWithTitle:NSLocalizedString(@"Delete Article", @"Title of a menu item")
                               action:@selector(delete:)
                        keyEquivalent:@""];
    [articleListMenu addItemWithTitle:NSLocalizedString(@"Restore Article", @"Title of a menu item")
                               action:@selector(restore:)
                        keyEquivalent:@""];
    [articleListMenu addItemWithTitle:NSLocalizedString(@"Download Enclosure", @"Title of a menu item")
                               action:@selector(downloadEnclosure:)
                        keyEquivalent:@""];
    [articleListMenu addItem:[NSMenuItem separatorItem]];
    [articleListMenu addItemWithTitle:NSLocalizedString(@"Open Subscription Home Page", @"Title of a menu item")
                               action:@selector(viewSourceHomePage:)
                        keyEquivalent:@""];
    [articleListMenu addItemWithTitle:NSLocalizedString(@"Open Article Page", @"Title of a menu item")
                               action:@selector(viewArticlePages:)
                        keyEquivalent:@""];

    articleListMenu.delegate = self;
    articleList.menu = articleListMenu;

    // Set the target for double-click actions
    articleList.doubleAction = @selector(doubleClickRow:);
    articleList.delegate = self;
    articleList.dataSource = self;
    articleList.target = self;
    articleList.accessibilityValueDescription = NSLocalizedString(@"Articles", nil);
}

/* doubleClickRow
 * Handle double-click on the selected article. Open the original feed item in
 * the default browser, the same way as the Open Article Page command.
 */
-(IBAction)doubleClickRow:(id)sender
{
    if (articleList.clickedRow != -1) {
        [self.appController viewArticlePages:sender];
    }
}

/* ensureSelectedArticle
 * Ensure that there is a selected article and that it is visible.
 */
-(void)ensureSelectedArticle
{
    if (articleList.selectedRow == -1) {
        [self makeRowSelectedAndVisible:0];
    } else {
        [articleList scrollRowToVisible:articleList.selectedRow];
    }
}

/* updateVisibleFields
 * Redraws the rows after a field was shown or hidden.
 */
-(void)updateVisibleFields
{
    [self updateArticleListRowHeight];
    [articleList reloadData];
}

/* saveTableSettings
 * Save the current folder and article, and the fields shown in the list.
 */
-(void)saveTableSettings
{
    Preferences * prefs = [Preferences standardPreferences];

    // Remember the current folder and article
    NSString * guid = self.selectedArticle.guid;
    [prefs setInteger:self.articleController.currentFolderId forKey:MAPref_CachedFolderID];
    [prefs setString:(guid != nil ? guid : @"") forKey:MAPref_CachedArticleGUID];

    // Remember the fields shown in the list
    NSMutableArray * shownFields = [[NSMutableArray alloc] init];
    for (Field * field in Database.sharedManager.fields) {
        if (field.isVisible) {
            [shownFields addObject:field.name];
        }
    }
    [prefs setObject:shownFields forKey:MAPref_ArticleListFields];
}

/* setTableViewFont
 * Gets the fonts of the article list: the titles are bold when the
 * preference asks for it, the other lines use the plain font.
 */
-(void)setTableViewFont
{
    Preferences * prefs = [Preferences standardPreferences];
    articleListFont = prefs.articleListFont;
    articleListTitleFont = [prefs boolForKey:MAPref_ShowUnreadArticlesInBold] ? [[NSFontManager sharedFontManager] convertWeight:YES ofFont:articleListFont] : articleListFont;
    [self updateArticleListRowHeight];
}

/* setUpCellView
 * Gives an article row the fonts and lines of the fields shown in the list,
 * the same for every row.
 */
-(void)setUpCellView:(VNAArticleCellView *)cellView
{
    Database * db = [Database sharedManager];
    [cellView setTitleFont:articleListTitleFont otherFont:articleListFont];
    cellView.showsUnreadDot = [db fieldByName:MA_Field_Read].isVisible;
    cellView.showsDetailLine = self.detailFields.count > 0;
    cellView.showsSummaryLine = [db fieldByName:MA_Field_Summary].isVisible;
    cellView.showsLinkLine = [db fieldByName:MA_Field_Link].isVisible;
}

/* updateArticleListRowHeight
 * Every row shows the same lines, so the list measures one and gives its
 * height to all rows, the empty area below them included.
 */
-(void)updateArticleListRowHeight
{
    if (articleListFont == nil) {
        return;
    }
    VNAArticleCellView * sizingView = [[VNAArticleCellView alloc] initWithFrame:NSZeroRect];
    [self setUpCellView:sizingView];
    sizingView.title = @"X";
    sizingView.detail = @"X";
    sizingView.summary = @"X";
    sizingView.link = @"X";
    articleList.rowHeight = ceil(sizingView.fittingSize.height);
}

/* detailFields
 * The visible fields that an article row shows on its detail line: every
 * field the user can show, except the ones with a place of their own.
 */
-(NSArray<Field *> *)detailFields
{
    NSArray * ownPlace = @[MA_Field_Read, MA_Field_Flagged, MA_Field_HasEnclosure,
                           MA_Field_Subject, MA_Field_Summary, MA_Field_Link];
    NSMutableArray<Field *> * fields = [NSMutableArray array];
    for (Field * field in Database.sharedManager.fields) {
        if (field.isVisible && (field.customizationOptions & VNAFieldCustomizationVisibility)
            && ![ownPlace containsObject:field.name]) {
            [fields addObject:field];
        }
    }
    return fields;
}

/* stringForField
 * The text of a field of the article, as the article list shows it.
 */
-(NSString *)stringForField:(NSString *)identifier ofArticle:(Article *)theArticle
{
    if ([identifier isEqualToString:MA_Field_LastUpdate]) {
        return [NSDateFormatter vna_relativeDateStringFromDate:theArticle.lastUpdate];
    } else if ([identifier isEqualToString:MA_Field_PublicationDate]) {
        return [NSDateFormatter vna_relativeDateStringFromDate:theArticle.publicationDate];
    } else if ([identifier isEqualToString:MA_Field_Folder]) {
        return [Database.sharedManager folderFromID:theArticle.folderId].name;
    } else if ([identifier isEqualToString:MA_Field_Author]) {
        return theArticle.author;
    } else if ([identifier isEqualToString:MA_Field_Link]) {
        return theArticle.link;
    } else if ([identifier isEqualToString:MA_Field_Subject]) {
        return theArticle.title;
    } else if ([identifier isEqualToString:MA_Field_Summary]) {
        return theArticle.summary;
    } else if ([identifier isEqualToString:MA_Field_Enclosure]) {
        return theArticle.enclosure;
    }
    [NSException raise:@"ArticleListView unknown table column identifier exception" format:@"Unknown table column identifier: %@", identifier];
    return @"";
}

/* scrollToArticle
 * Moves the selection to the specified article.
 */
-(void)scrollToArticle:(NSString *)guid
{
    if (guid != nil) {
        NSInteger rowIndex = 0;
        for (Article * thisArticle in self.articleController.allArticles) {
            if ([thisArticle.guid isEqualToString:guid]) {
                [self makeRowSelectedAndVisible:rowIndex];
                return;
            }
            ++rowIndex;
        }
    } else {
        [articleList scrollRowToVisible:0];
    }

    [articleList deselectAll:self];
    [self refreshArticleAtCurrentRow];
}

/* previewView
 * Return the view that contains the article preview.
 */
-(NSView *)previewView
{
    return self.articleTextView;
}

/* mainView
 * Return the primary view of this view.
 */
-(NSView *)mainView
{
    return articleList;
}

/* makeTextStandardSize
 * Reset webview text size to default
 */
-(IBAction)makeTextStandardSize:(id)sender
{
    [articleText resetTextSize];
}

/* makeTextSmaller
 * Make webview text size smaller
 */
-(IBAction)makeTextSmaller:(id)sender
{
    [articleText decreaseTextSize];
}

/* makeTextLarger
 * Make webview text size larger
 */
-(IBAction)makeTextLarger:(id)sender
{
    [articleText increaseTextSize];
}

- (BOOL)acceptsFirstResponder
{
    return YES;
}

/* selectedArticle
 * Returns the selected article, or nil if no article is selected.
 */
-(Article *)selectedArticle
{
    NSInteger currentSelectedRow = articleList.selectedRow;
    return (currentSelectedRow >= 0 && currentSelectedRow < self.articleController.allArticles.count) ? self.articleController.allArticles[currentSelectedRow] : nil;
}

/* printDocument
 * Print the active article.
 */
-(void)printDocument:(id)sender
{
    [articleText print:sender];
}

/* handleArticleListFontChange
 * Called when the user changes the article list font and/or size in the Preferences
 */
-(void)handleArticleListFontChange:(NSNotification *)note
{
    [self setTableViewFont];
    if (self == self.articleController.mainArticleView) {
        [articleList reloadData];
    }
}

/* handleReadingPaneChange
 * Respond to the change to the reading pane orientation.
 */
-(void)handleReadingPaneChange:(NSNotification *)notification
{
    if (self == self.articleController.mainArticleView) {
        [self setOrientation:[Preferences standardPreferences].layout];
    }
}

/* handleTextSizeChange
 * Respond to a change of the article text size
 */
-(void)handleTextSizeChange:(NSNotification *)notification
{
    if (self == self.articleController.mainArticleView) {
        [self performSelector:@selector(refreshArticleAtCurrentRow) withObject:nil afterDelay:0.0];
    }
}

/* setOrientation
 * Puts the article preview below the article list or beside it.
 */
-(void)setOrientation:(NSInteger)newLayout
{
    splitView2.autosaveName = nil;
    splitView2.vertical = (newLayout == VNALayoutPreviewRight);
    if (splitView2.vertical) {
        splitView2.dividerStyle = NSSplitViewDividerStyleThin;
        splitView2.autosaveName = @"Vienna3SplitView2CondensedLayout";
    } else {
        splitView2.dividerStyle = NSSplitViewDividerStylePaneSplitter;
        splitView2.autosaveName = @"Vienna3SplitView2ReportLayout";
    }
    [splitView2 display];
}

/* makeRowSelectedAndVisible
 * Selects the specified row in the table and makes it visible by
 * scrolling it to the center of the table.
 */
-(void)makeRowSelectedAndVisible:(NSInteger)rowIndex
{
    if (self.articleController.allArticles.count == 0u) {
        [articleList deselectAll:self];
    } else if (rowIndex != articleList.selectedRow) {
        [articleList selectRowIndexes:[NSIndexSet indexSetWithIndex:rowIndex] byExtendingSelection:NO];

        // make sure our current selection is visible
        [articleList scrollRowToVisible:rowIndex];
        // then try to center it in the list
        NSInteger pageSize = [articleList rowsInRect:articleList.visibleRect].length;
        NSInteger lastRow = articleList.numberOfRows - 1;
        NSInteger visibleRow = rowIndex + (pageSize / 2);

        if (visibleRow > lastRow) {
            visibleRow = lastRow;
        }
        [articleList scrollRowToVisible:visibleRow];
    }
}

/*
 * viewNextUnreadInFolder
 * Search the following unread article in the current folder
 * and select it if found
 */
-(BOOL)viewNextUnreadInFolder
{
    return [self viewNextUnreadInCurrentFolder:(articleList.selectedRow + 1)];
}

/* viewNextUnreadInCurrentFolder
 * Select the next unread article in the current folder after currentRow.
 */
-(BOOL)viewNextUnreadInCurrentFolder:(NSInteger)currentRow
{
    if (currentRow < 0) {
        currentRow = 0;
    }

    NSArray * allArticles = self.articleController.allArticles;
    NSInteger totalRows = allArticles.count;
    Article * theArticle;
    while (currentRow < totalRows) {
        theArticle = allArticles[currentRow];
        if (!theArticle.isRead) {
            [self makeRowSelectedAndVisible:currentRow];
            return YES;
        }
        ++currentRow;
    }
    return NO;
}

// Display the enclosure view below the article list view.
- (void)showEnclosureView {
    NSUserDefaults *userDefaults = NSUserDefaults.standardUserDefaults;
    if (![userDefaults boolForKey:MAPref_ShowEnclosureBar]) {
        return;
    }

    if (![self.contentStackView.views containsObject:self.enclosureView]) {
        self.articleTextView.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentStackView addView:self.enclosureView
                            inGravity:NSStackViewGravityTop];
    }
}

// Hide the enclosure view if it is present.
- (void)hideEnclosureView {
    if ([self.contentStackView.views containsObject:self.enclosureView]) {
        self.articleTextView.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentStackView removeView:self.enclosureView];
    }
}

/* selectFirstUnreadInFolder
 * Moves the selection to the first unread article in the current article list or the
 * first article if the folder has no unread articles.
 */
-(BOOL)selectFirstUnreadInFolder
{
    BOOL result = [self viewNextUnreadInCurrentFolder:-1];
    if (!result) {
        NSInteger count = self.articleController.allArticles.count;
        if (count > 0) {
            [self makeRowSelectedAndVisible:0];
        }
    }
    return result;
}

/* performFindPanelAction
 * Implement the search action.
 */
-(void)performFindPanelAction:(NSInteger)actionTag
{
    [self.articleController reloadArrayOfArticles];

    // This action is send continuously by the filter field, so make sure not the mark read while searching
    if (articleList.selectedRow < 0 && self.articleController.allArticles.count > 0 ) {
        BOOL shouldSelectArticle = YES;
        if ([Preferences standardPreferences].markReadInterval > 0.0f) {
            Article * article = self.articleController.allArticles[0u];
            if (!article.isRead) {
                shouldSelectArticle = NO;
            }
        }
        if (shouldSelectArticle) {
            [self makeRowSelectedAndVisible:0];
        }
    }
}

/* refreshFolder
 * Refreshes the current folder by applying the current sort or thread
 * logic and redrawing the article list. The selected article is preserved
 * and restored on completion of the refresh.
 */
-(void)refreshFolder:(NSInteger)refreshFlag
{
    blockSelectionHandler = YES;

    Article * currentSelectedArticle = self.selectedArticle;

    switch (refreshFlag) {
        case VNARefreshRedrawList:
            break;
        case VNARefreshReapplyFilter:
            [self.articleController refilterArrayOfArticles];
            [self.articleController sortArticles];
            break;
        case VNARefreshSortAndRedraw:
            [self.articleController sortArticles];
            break;
    }

    [articleList reloadData];
    [self scrollToArticle:currentSelectedArticle.guid];

    blockSelectionHandler = NO;
}

/* refreshImmediatelyArticleAtCurrentRow
 * Refreshes the article at the current selected row.
 */
-(void)refreshImmediatelyArticleAtCurrentRow
{
    [self refreshArticlePane];

    Article * theArticle = self.selectedArticle;
    if (theArticle != nil && !theArticle.isRead) {
        CGFloat interval = [Preferences standardPreferences].markReadInterval;
        if (interval > 0 && !isAppInitialising) {
            markReadTimer = [NSTimer scheduledTimerWithTimeInterval:(double)interval
                                                             target:self
                                                           selector:@selector(markCurrentRead:)
                                                           userInfo:nil
                                                            repeats:NO];
        }
    }
}

/* refreshArticleAtCurrentRow
 * Refreshes the article at the current selected row.
 */
-(void)refreshArticleAtCurrentRow
{
    Article * article = self.selectedArticle;
    if (article == nil) {
        [articleText setArticles:@[]];
        [self hideEnclosureView];
    } else {
        [self refreshImmediatelyArticleAtCurrentRow];

        // Add this to the backtrack list
        NSString * guid = article.guid;
        [self.articleController addBacktrack:guid];
    }
}

/* handleRefreshArticle
 * Respond to the notification to refresh the current article pane.
 */
-(void)handleRefreshArticle:(NSNotification *)nc
{
    if (self == self.articleController.mainArticleView && !isAppInitialising) {
        [self refreshArticlePane];
    }
}

/* refreshArticlePane
 * Updates the article pane for the current selected article.
 */
-(void)refreshArticlePane
{
    Article * article = self.selectedArticle;

    if (article == nil) {
        // Clear out the page.
        [articleText setArticles:@[]];
    } else {
        // Set the article to the HTML from the RSS feed.
        [articleText setArticles:@[article]];
    }

    // Show the enclosure view if the article has an enclosure.
    if (!article.hasEnclosure) {
        [self hideEnclosureView];
    } else {
        [self showEnclosureView];
        [self.enclosureView setEnclosureFile:article.enclosure];
    }
}

/* markCurrentRead
 * Mark the current article as read.
 */
-(void)markCurrentRead:(NSTimer *)aTimer
{
    Article * theArticle = self.selectedArticle;
    if (theArticle != nil && !theArticle.isRead && ![Database sharedManager].readOnly) {
        [self.articleController markArticleReadWhileReading:theArticle];
    }
}

/* numberOfRowsInTableView [datasource]
 * Datasource for the table view. Return the total number of rows we'll display which
 * is equivalent to the number of articles in the current folder.
 */
-(NSInteger)numberOfRowsInTableView:(NSTableView *)aTableView
{
    return self.articleController.allArticles.count;
}

/* viewForTableColumn [delegate]
 * The row of an article, showing the fields the user chose.
 */
-(NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)tableColumn row:(NSInteger)row
{
    NSArray * allArticles = self.articleController.allArticles;
    if (row < 0 || row >= (NSInteger)allArticles.count) {
        return nil;
    }
    Article * theArticle = allArticles[row];
    Database * db = [Database sharedManager];

    VNAArticleCellView * cellView = [tableView makeViewWithIdentifier:VNAArticleCellViewIdentifier owner:self];
    if (cellView == nil) {
        cellView = [[VNAArticleCellView alloc] initWithFrame:NSZeroRect];
        cellView.identifier = VNAArticleCellViewIdentifier;
    }
    [self setUpCellView:cellView];
    cellView.unread = !theArticle.isRead;
    cellView.revised = theArticle.isRevised;
    cellView.flagged = [db fieldByName:MA_Field_Flagged].isVisible && theArticle.isFlagged;
    cellView.hasEnclosure = [db fieldByName:MA_Field_HasEnclosure].isVisible && theArticle.hasEnclosure;
    cellView.title = [db fieldByName:MA_Field_Subject].isVisible ? theArticle.title : nil;

    NSMutableArray<NSString *> * details = [NSMutableArray array];
    for (Field * field in self.detailFields) {
        NSString * detail = [self stringForField:field.name ofArticle:theArticle];
        if (!detail.vna_isBlank) {
            [details addObject:detail];
        }
    }
    cellView.detail = [details componentsJoinedByString:@" - "];
    cellView.summary = [db fieldByName:MA_Field_Summary].isVisible ? theArticle.summary : nil;
    cellView.link = [db fieldByName:MA_Field_Link].isVisible ? theArticle.link : nil;
    return cellView;
}

/* selectionIndexesForProposedSelection [delegate]
 * The user can't leave the list without a selected article: a click in the empty
 * area below the articles keeps the current selection. Only user actions come here,
 * so the code can still clear the selection, as when switching folders.
 */
-(NSIndexSet *)tableView:(NSTableView *)tableView selectionIndexesForProposedSelection:(NSIndexSet *)proposedSelectionIndexes
{
    if (proposedSelectionIndexes.count == 0 && tableView.numberOfRows > 0) {
        return tableView.selectedRowIndexes;
    }
    return proposedSelectionIndexes;
}

/* tableViewSelectionDidChange [delegate]
 * Handle the selection changing in the table view unless blockSelectionHandler is set.
 */
-(void)tableViewSelectionDidChange:(NSNotification *)aNotification
{
    // The article pane already shows the current article: nothing to refresh.
    Article * article = self.selectedArticle;
    if (article != nil && articleText.articles.firstObject == article) {
        return;
    }

    [markReadTimer invalidate];
    markReadTimer = nil;

    if (!blockSelectionHandler) {
        [self refreshArticleAtCurrentRow];
    }
}

// This is the common pasteboard code for an article item
- (id<NSPasteboardWriting>)pasteboardWriterForIndex:(NSUInteger)msgIndex
{
    NSPasteboardItem *pboardItem = [[NSPasteboardItem alloc] init];

    Article *thisArticle = self.articleController.allArticles[msgIndex];
    NSString *msgTitle = thisArticle.title;
    NSString *msgLink = thisArticle.link;

    if (msgLink) {
        [pboardItem setString:thisArticle.link forType:NSPasteboardTypeURL];
    }
    if (msgTitle) {
        [pboardItem setString:msgTitle forType:VNAPasteboardTypeURLName];
    }
    // Plain text
    NSString *fullPlainText = [NSString stringWithFormat:@"%@\n%@\n\n", msgTitle, thisArticle.summary];
    [pboardItem setString:fullPlainText forType:NSPasteboardTypeString];

    // For HTML, this hack is needed for multiple selections
    // because some apps will only recognize the first HTML element
    // while others will require that the numbers match
    if (msgIndex == articleList.selectedRowIndexes.firstIndex) {
        [self addHTMLRecapToPasteboardItem:pboardItem];
    } else {
        [pboardItem setString:@"" forType:NSPasteboardTypeHTML];
    }

    return pboardItem;
}

// This creates recapitulative type attached to the first item of the selection
- (void)addHTMLRecapToPasteboardItem:(NSPasteboardItem *)pboardItem
{
    NSIndexSet *rowIndexes = articleList.selectedRowIndexes;
    NSMutableString *fullHTMLText = [NSMutableString stringWithFormat:@"<!DOCTYPE html><html><head>"
                                                                      @"<meta http-equiv=\"content-type\" content=\"text/html; charset=UTF-8\"></head><body>"];

    NSUInteger rowIndex = rowIndexes.firstIndex;
    while (rowIndex != NSNotFound) {
        Article *article = self.articleController.allArticles[rowIndex];

        [fullHTMLText appendFormat:@"<header><div class=\"info\"><a href=\"%@\">%@</a></div></header>"
                                    "<div class=\"articleBodyStyle\">%@</div><br>",
                                   article.link, article.title, article.body];
        rowIndex = [rowIndexes indexGreaterThanIndex:rowIndex];
    }

    [fullHTMLText appendString:@"</body></html>"];
    [pboardItem setString:fullHTMLText.vna_stringByEscapingExtendedCharacters forType:NSPasteboardTypeHTML];
}

// Provides a pasteboard writer for dragging article items
- (id<NSPasteboardWriting>)tableView:(NSTableView *)tableView pasteboardWriterForRow:(NSInteger)row
{
    return [self pasteboardWriterForIndex:row];
}

/* markedArticleRange
 * Retrieve an array of selected articles.
 */
-(NSArray *)markedArticleRange
{
    NSMutableArray * articleArray = nil;
    if (articleList.numberOfSelectedRows > 0) {
        NSIndexSet * rowIndexes = articleList.selectedRowIndexes;
        NSUInteger  rowIndex = rowIndexes.firstIndex;

        articleArray = [NSMutableArray arrayWithCapacity:rowIndexes.count];
        while (rowIndex != NSNotFound) {
            [articleArray addObject:self.articleController.allArticles[rowIndex]];
            rowIndex = [rowIndexes indexGreaterThanIndex:rowIndex];
        }
    }
    return [articleArray copy];
}

/* itemsForMarkedRange
 */
-(NSArray *)itemsForMarkedRange
{
    return [articleList sharingItems];
}

/* dealloc
 * Clean up behind ourself.
 */
-(void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    NSUserDefaults *userDefaults = NSUserDefaults.standardUserDefaults;
    [userDefaults removeObserver:self
                      forKeyPath:MAPref_ShowStatusBar
                         context:VNAArticleListViewObserverContext];
    [userDefaults removeObserver:self
                      forKeyPath:MAPref_ShowEnclosureBar
                         context:VNAArticleListViewObserverContext];
    [userDefaults removeObserver:self
                      forKeyPath:MAPref_ShowUnreadArticlesInBold
                         context:VNAArticleListViewObserverContext];
    [userDefaults removeObserver:self
                      forKeyPath:MAPref_AlternateArticleListRowColors
                         context:VNAArticleListViewObserverContext];
    [articleList setDelegate:nil];
}

// MARK: Key-value observation

- (void)observeValueForKeyPath:(NSString *)keyPath
                      ofObject:(id)object
                        change:(NSDictionary<NSKeyValueChangeKey,id> *)change
                       context:(void *)context
{
    if (context != VNAArticleListViewObserverContext) {
        [super observeValueForKeyPath:keyPath
                             ofObject:object
                               change:change
                              context:context];
        return;
    }

    if ([keyPath isEqualToString:MAPref_ShowStatusBar]) {
        BOOL isStatusBarShown = [Preferences standardPreferences].showStatusBar;
        if (isStatusBarShown && !self.statusBar) {
            self.statusBar = [OverlayStatusBar new];
            [self.articleTextView addSubview:self.statusBar];
        } else if (!isStatusBarShown && self.statusBar) {
            [self.statusBar removeFromSuperview];
            self.statusBar = nil;
        }
        return;
    }

    if ([keyPath isEqualToString:MAPref_ShowEnclosureBar]) {
        NSNumber *showEnclosureBar = change[NSKeyValueChangeNewKey];
        if (showEnclosureBar.boolValue) {
            [self refreshArticlePane];
        } else {
            [self hideEnclosureView];
        }
        return;
    }

    if ([keyPath isEqualToString:MAPref_ShowUnreadArticlesInBold]) {
        [self setTableViewFont];
        if (self == self.articleController.mainArticleView) {
            [articleList reloadData];
        }
        return;
    }

    if ([keyPath isEqualToString:MAPref_AlternateArticleListRowColors]) {
        articleList.usesAlternatingRowBackgroundColors =
            [NSUserDefaults.standardUserDefaults boolForKey:MAPref_AlternateArticleListRowColors];
        return;
    }

    //TODO
}

// MARK: CustomWKHoverUIDelegate

-(void)hoveredWithLink:(NSString *)link {
    self.statusBar.label = link;
}

// MARK: ArticleView delegate

@synthesize error;

// MARK: - NSMenuDelegate

// Called when the popup menu is opened on the table. We ensure that the item under the
// cursor is selected.
- (void)menuWillOpen:(NSMenu *)menu
{
    NSInteger clickedRow = articleList.clickedRow;
    if (clickedRow < 0) {
        return;
    }
    // Select the row under the cursor if it isn't already selected
    if (articleList.numberOfSelectedRows <= 1) {
        blockSelectionHandler = YES; // the article pane is refreshed once, below
        if (clickedRow != articleList.selectedRow) {
            [articleList selectRowIndexes:[NSIndexSet indexSetWithIndex:clickedRow]
                     byExtendingSelection:NO];
            // will perform a refresh once the menu is deselected
            [self performSelector:@selector(refreshArticleAtCurrentRow)
                       withObject:nil
                       afterDelay:0.0];
        }
        blockSelectionHandler = NO;
    }
}

// MARK: - NSSplitViewDelegate

- (CGFloat)splitView:(NSSplitView *)splitView
    constrainMinCoordinate:(CGFloat)proposedMinimumPosition
               ofSubviewAt:(NSInteger)dividerIndex
{
    if (splitView.isVertical) {
        return proposedMinimumPosition + VNAMinimumArticleListViewWidth;
    } else {
        return proposedMinimumPosition + VNAMinimumArticleListViewHeight;
    }
}

- (CGFloat)splitView:(NSSplitView *)splitView
    constrainMaxCoordinate:(CGFloat)proposedMaximumPosition
               ofSubviewAt:(NSInteger)dividerIndex
{
    return proposedMaximumPosition;
}

@end
