//
//  AppController+Search.m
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
#import "Preferences.h"
#import "SearchPanel.h"
#import "SearchMethod.h"
#import "Article.h"
#import "Field.h"
#import "Folder.h"
#import "Vienna-Swift.h"

@implementation AppController (Search)

/* searchFieldMenu
 * Allocates a popup menu for one of the search fields we use.
 */
-(NSMenu *)searchFieldMenu
{
    NSMenu * cellMenu = [NSMenu new];

    NSMenuItem * item = [[NSMenuItem alloc] initWithTitle:NSLocalizedString(@"Recent Searches", nil) action:NULL keyEquivalent:@""];
    item.tag = NSSearchFieldRecentsTitleMenuItemTag;
    [cellMenu insertItem:item atIndex:0];

    item = [[NSMenuItem alloc] initWithTitle:NSLocalizedString(@"Recents", nil) action:NULL keyEquivalent:@""];
    item.tag = NSSearchFieldRecentsMenuItemTag;
    [cellMenu insertItem:item atIndex:1];

    item = [[NSMenuItem alloc] initWithTitle:NSLocalizedString(@"Clear Recent Searches", nil) action:NULL keyEquivalent:@""];
    item.tag = NSSearchFieldClearRecentsMenuItemTag;
    [cellMenu insertItem:item atIndex:2];

    SearchMethod * searchMethod;
    NSString * friendlyName;

    [cellMenu addItem: [NSMenuItem separatorItem]];

    NSArray *builtInSearchMethods = @[
        SearchMethod.allArticlesSearchMethod,
        SearchMethod.searchForFoldersMethod
    ];

    // Add all built-in search methods to the menu.
    for (searchMethod in builtInSearchMethods) {
        friendlyName = searchMethod.displayName;
        item = [[NSMenuItem alloc] initWithTitle:friendlyName
                                          action:@selector(setSearchMethod:)
                                   keyEquivalent:@""];
        item.representedObject = searchMethod;

        // Is this the currently set search method? If yes, mark it as such.
        if (searchMethod == [Preferences standardPreferences].searchMethod) {
            item.state = NSControlStateValueOn;
        }

        if (searchMethod == SearchMethod.searchForFoldersMethod) {
            [cellMenu addItem:[NSMenuItem separatorItem]];
        }

        [cellMenu addItem:item];
    }

    return cellMenu;
}

/* setSearchMethod
 */
-(void)setSearchMethod:(NSMenuItem *)sender
{
    [Preferences standardPreferences].searchMethod = sender.representedObject;
    ((NSSearchFieldCell *)self.toolbarSearchField.cell).placeholderString = sender.title;
}

/* localPerformFindPanelAction
 * The default handler for the Find actions is the first responder. Unfortunately the
 * WebView, although it claims to implement this, doesn't. So we redirect the Find
 * commands here and trap the case where the webview has first responder status and
 * handle it especially. For other first responders, we pass this command through.
 */
-(IBAction)localPerformFindPanelAction:(id)sender
{
    NSInteger action = [sender tag];
    switch (action) {
        case NSFindPanelActionSetFindString:
            self.searchString = self.currentTextSelection;
            break;

        case NSFindPanelActionShowFindPanel:
            [self setFocusToSearchField:self];
            break;

        default:
            break;
    }
}

/* updateSearchPlaceholder
 * Update the search placeholder string in the search field.
 */
-(void)updateSearchPlaceholder
{
    self.toolbarSearchField.placeholderString = [Preferences standardPreferences].searchMethod.displayName;
}

/* setFocusToSearchField
 * Put the input focus on the search field.
 */
-(IBAction)setFocusToSearchField:(id)sender
{
    if (self.mainWindow.toolbar.visible && [self toolbarItemWithIdentifier:@"SearchItem"] && self.mainWindow.toolbar.displayMode != NSToolbarDisplayModeLabelOnly) {
        [self.mainWindow makeFirstResponder:self.toolbarSearchField];
    } else {
        if (!searchPanel) {
            searchPanel = [[SearchPanel alloc] init];
        }
        [searchPanel runSearchPanel:self.mainWindow];
    }
}

- (IBAction)searchUsingTreeFilter:(id)sender
{
    if ([sender isKindOfClass:[NSSearchField class]]) {
        NSString *searchString = ((NSSearchField *)sender).stringValue;
        [self.foldersTree setSearch:searchString];
    } else if ([sender isKindOfClass:[SearchMethod class]]) {
        [self.foldersTree setSearch:self.searchString];
    } else if ([sender isKindOfClass:[NSButton class]]) {
        // Send an empty string to cancel the search.
        [self.foldersTree setSearch:[NSString string]];
        self.mainWindowController.toolbarSearchField.stringValue = @"";
    }
    [self.mainWindow makeFirstResponder:self.foldersTree.mainView];
}

/* searchUsingToolbarTextField
 * Executes a search using the search field on the toolbar.
 */
-(IBAction)searchUsingToolbarTextField:(id)sender
{
    if ([sender isKindOfClass:[NSMenuItem class]]) {
        if (!searchPanel) {
            searchPanel = [[SearchPanel alloc] init];
        }
        [searchPanel runSearchPanel:self.mainWindow];
    } else {
        self.searchString = self.toolbarSearchField.stringValue;
        SearchMethod * currentSearchMethod = [Preferences standardPreferences].searchMethod;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        [self performSelector:currentSearchMethod.handler withObject: currentSearchMethod];
#pragma clang diagnostic pop
    }
}

/* performAllArticlesSearch
 * Searches for the current searchString in all articles.
 */
-(void)performAllArticlesSearch
{
    [self searchArticlesWithString:self.searchString];
}

/* searchArticlesWithString
 * Do the actual article search. The database is called to set the search string
 * and then we make sure the search folder is selected so that the subsequent
 * reload will be scoped by the search string.
 */
-(void)searchArticlesWithString:(NSString *)theSearchString
{
    if (!theSearchString.vna_isBlank) {
        db.searchString = theSearchString;
        if (self.foldersTree.actualSelection != db.searchFolderId) {
            [self.foldersTree selectFolder:db.searchFolderId];
        } else {
            [self.articleController reloadArrayOfArticles];
        }
    }
}

@end
