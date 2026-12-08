//
//  AppController+Articles.m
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
#import "Constants.h"
#import "Preferences.h"
#import "HelperFunctions.h"
#import "ArticleListView.h"
#import "Article.h"
#import "Folder.h"
#import "Vienna-Swift.h"

@implementation AppController (Articles)

/* printDocument
 * Print the selected articles in the article window.
 */
-(IBAction)printDocument:(id)sender
{
    [(id)self.articleController.mainArticleView printDocument:sender];
}

/* viewArticlePages
 * Display the selected articles in the default browser.
 */
-(IBAction)viewArticlePages:(id)sender
{
    NSArray * articleArray = self.articleController.markedArticleRange;
    Article * currentArticle;

    if (articleArray.count > 0) {

        NSMutableArray * articlesWithLinks = [NSMutableArray arrayWithCapacity:articleArray.count];
        NSMutableArray * urls = [NSMutableArray arrayWithCapacity:articleArray.count];

        for (currentArticle in articleArray) {
            if (currentArticle && !currentArticle.link.vna_isBlank) {
                [articlesWithLinks addObject:currentArticle];
                NSURL * theURL = [NSURL URLWithString:currentArticle.link];
                if (theURL == nil) {
                    theURL = cleanedUpUrlFromString(currentArticle.link);
                }
                [urls addObject:theURL];
            }
        }
        [self openURLsInDefaultBrowser:urls];

        if ([[Preferences standardPreferences] boolForKey:MAPref_MarkReadOnOpen] && !db.readOnly) {
            [self.articleController markReadByArray:articlesWithLinks readFlag:YES];
        }
    }
}

// Returns the first view inside `view` (or `view` itself) that can take the focus.
static NSView *VNAFirstFocusableView(NSView *view)
{
    if (view == nil || view.acceptsFirstResponder) {
        return view;
    }
    for (NSView *subview in view.subviews) {
        NSView *found = VNAFirstFocusableView(subview);
        if (found) {
            return found;
        }
    }
    return nil;
}

-(BOOL)handleKeyDown:(NSEvent *)event
{
    if (event.type != NSEventTypeKeyDown && event.characters.length != 1) {
        return NO;
    }
    unichar keyChar = [event.characters characterAtIndex:0];
    NSEventModifierFlags flags = event.modifierFlags;
    BOOL commandOption = (flags & NSEventModifierFlagCommand) && (flags & NSEventModifierFlagOption);
    if (commandOption && keyChar == NSLeftArrowFunctionKey) {
        [self.mainWindow selectPreviousTab:nil];
        return YES;
    }
    if (commandOption && keyChar == NSRightArrowFunctionKey) {
        [self.mainWindow selectNextTab:nil];
        return YES;
    }

    // Tab / Shift-Tab: cycle the focus through subscriptions, articles and preview
    BOOL otherModifiers = flags & (NSEventModifierFlagCommand | NSEventModifierFlagControl | NSEventModifierFlagOption);
    if ((keyChar == NSTabCharacter || keyChar == NSBackTabCharacter) && !otherModifiers) {
        NSView *folders = self.foldersTree.mainView;
        NSView *articles = self.articleController.mainArticleView.mainView;
        NSView *previewContainer = [(ArticleListView *)self.articleController.mainArticleView previewView];
        NSView *preview = VNAFirstFocusableView(previewContainer);

        NSMutableArray<NSView *> *panes = [NSMutableArray arrayWithObjects:folders, articles, nil];
        NSMutableArray<NSView *> *containers = [NSMutableArray arrayWithObjects:folders, articles, nil];
        if (preview) {
            [panes addObject:preview];
            [containers addObject:previewContainer];
        }

        NSInteger current = 0;
        NSResponder *responder = self.mainWindow.firstResponder;
        for (NSInteger i = 0; i < (NSInteger)containers.count; ++i) {
            if ([responder isKindOfClass:[NSView class]] && [(NSView *)responder isDescendantOf:containers[i]]) {
                current = i;
                break;
            }
        }
        NSInteger count = (NSInteger)panes.count;
        NSInteger step = (keyChar == NSTabCharacter) ? 1 : -1;
        NSView *target = panes[(current + step + count) % count];
        [self.mainWindow makeFirstResponder:target];
        if (target == articles && self.articleController.selectedArticle == nil) {
            [self.articleController ensureSelectedArticle];
        }
        return YES;
    }
    return NO;
}

/* viewFirstUnread
 * Moves the selection to the first unread article.
 */
-(IBAction)viewFirstUnread:(id)sender
{
    if (db.countOfUnread > 0) {
        [self.mainWindow makeFirstResponder:self.articleController.mainArticleView.mainView];
        [self.articleController displayFirstUnread];
    } else {
        [self.mainWindow makeFirstResponder:(self.selectedArticle != nil) ? self.articleController.mainArticleView.mainView : self.foldersTree.mainView];
    }
}

/* viewNextUnread
 * Moves the selection to the next unread article.
 */
-(IBAction)viewNextUnread:(id)sender
{
    if (db.countOfUnread > 0) {
        [self.mainWindow makeFirstResponder:self.articleController.mainArticleView.mainView];
        [self.articleController displayNextUnread];
    } else {
        [self.mainWindow makeFirstResponder:(self.selectedArticle != nil) ? self.articleController.mainArticleView.mainView : self.foldersTree.mainView];
    }
}

/* clearUndoStack
 * Clear the undo stack for instances when the last action invalidates
 * all previous undoable actions.
 */
-(void)clearUndoStack
{
    [self.mainWindow.undoManager removeAllActions];
}

/* skipFolder
 * Mark all articles in the current folder read then skip to the next folder with
 * unread articles.
 */
-(IBAction)skipFolder:(id)sender
{
    if (!db.readOnly) {
        [self.articleController markAllFoldersReadByArray:self.foldersTree.selectedFolders];
        if (db.countOfUnread > 0) {
            [self.articleController displayNextFolderWithUnread];
        }
    }
}

/* markAllRead
 * Mark all articles read in the selected folders.
 */
-(IBAction)markAllRead:(id)sender
{
    if (!db.readOnly) {
        [self.articleController markAllFoldersReadByArray:self.foldersTree.selectedFolders];
    }
}

/* markAllSubscriptionsRead
 * Mark all subscriptions as read
 */
-(IBAction)markAllSubscriptionsRead:(id)sender
{
    if (!db.readOnly) {
        [self.articleController markAllFoldersReadByArray:[self.foldersTree folders:0]];
    }
}

/* viewSourceHomePage
 * Display the web site associated with this feed, if there is one.
 */
-(IBAction)viewSourceHomePage:(id)sender
{
    Article * thisArticle = self.selectedArticle;
    Folder * folder = (thisArticle) ? [db folderFromID:thisArticle.folderId] : [db folderFromID:self.foldersTree.actualSelection];
    if (thisArticle || folder.type == VNAFolderTypeRSS) {
        [self openURLFromString:folder.homePage];
    }
}

- (IBAction)openHomePage:(id)sender
{
    NSBundle *bundle = NSBundle.mainBundle;
    NSString *urlString = [bundle objectForInfoDictionaryKey:@"VNAHomePage"];
    [self openURLInDefaultBrowser:[NSURL URLWithString:urlString]];
}

@end
