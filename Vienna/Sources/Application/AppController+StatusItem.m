//
//  AppController+StatusItem.m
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

#import "Constants.h"
#import "Preferences.h"
#import "Vienna-Swift.h"
#import "GeneratedAssetSymbols.h"

@implementation AppController (StatusItem)

- (void)handleUpdateUnreadCount:(NSNotification *)nc
{
    [self showUnreadCountOnApplicationIconAndWindowTitle];
}

/* showUnreadCountOnApplicationIconAndWindowTitle
 * Update the Vienna application icon to show the number of unread articles.
 */
- (void)showUnreadCountOnApplicationIconAndWindowTitle {
    @synchronized(NSApp.dockTile) {
        NSInteger currentCountOfUnread = db.countOfUnread;

        // Always update the app status icon first
        [self setAppStatusBarIcon];

        // Don't show a count if there are no unread articles
        if (currentCountOfUnread <= 0) {
            NSApp.dockTile.badgeLabel = nil;
            self.mainWindowController.unreadCount = 0;
        } else {
            if ([NSUserDefaults.standardUserDefaults boolForKey:MAPref_ShowUnreadCounts]) {
                NSApp.dockTile.badgeLabel = [NSString stringWithFormat:@"%li", currentCountOfUnread];
            } else {
                NSApp.dockTile.badgeLabel = nil;
            }
            self.mainWindowController.unreadCount = currentCountOfUnread;
        }
    }
}

/* showAppInStatusBar
 * Add or remove the app icon from the system status bar.
 */
-(void)showAppInStatusBar
{
    Preferences * prefs = [Preferences standardPreferences];
    if (prefs.showAppInStatusBar && appStatusItem == nil) {
        appStatusItem = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
        [self setAppStatusBarIcon];

        NSMenu * statusBarMenu = [NSMenu new];
        [statusBarMenu addItemWithTitle:NSLocalizedString(@"Show Main Window…", @"Title of a menu item")
                                 action:@selector(openVienna:)
                          keyEquivalent:@""];
        [statusBarMenu addItem:[NSMenuItem separatorItem]];
        [statusBarMenu addItemWithTitle:NSLocalizedString(@"New Subscription…", @"Title of a menu item in menu bar icon")
                                 action:@selector(newSubscription:)
                          keyEquivalent:@""];
        [statusBarMenu addItem:[NSMenuItem separatorItem]];
        [statusBarMenu addItemWithTitle:NSLocalizedString(@"Refresh All Subscriptions", @"Title of a menu item")
                                 action:@selector(refreshAllSubscriptions:)
                          keyEquivalent:@""];
        [statusBarMenu addItemWithTitle:NSLocalizedString(@"Mark All Subscriptions as Read", @"Title of a menu item")
                                 action:@selector(markAllSubscriptionsRead:)
                          keyEquivalent:@""];
        [statusBarMenu addItem:[NSMenuItem separatorItem]];
        [statusBarMenu addItemWithTitle:NSLocalizedStringWithDefaultValue(@"quitVienna.menuItem",
                                                                          nil,
                                                                          NSBundle.mainBundle,
                                                                          @"Quit Vienna",
                                                                          @"Title of a menu item")
                                 action:@selector(terminate:)
                          keyEquivalent:@""];
        appStatusItem.menu = statusBarMenu;
    } else if (!prefs.showAppInStatusBar && appStatusItem != nil) {
        [NSStatusBar.systemStatusBar removeStatusItem:appStatusItem];
        appStatusItem = nil;
    }
}

/* setAppStatusBarIcon
 * Set the appropriate application status bar icon depending on whether or not we have
 * any unread messages.
 */
-(void)setAppStatusBarIcon
{
    if (!appStatusItem) {
        return;
    }

    NSInteger unreadCount = db.countOfUnread;
    if (unreadCount == 0) {
        NSImage *statusBarImage = [NSImage imageNamed:ACImageNameStatusBarIcon];
        statusBarImage.template = YES;
        [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
            context.allowsImplicitAnimation = YES;
            appStatusItem.button.image = statusBarImage;
            appStatusItem.button.title = @"";
            appStatusItem.button.imagePosition = NSImageOnly;
        }];
    } else {
        NSImage *statusBarImage = [NSImage imageNamed:ACImageNameStatusBarIconUnread];
        statusBarImage.template = YES;
        [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
            context.allowsImplicitAnimation = YES;
            appStatusItem.button.image = statusBarImage;
            if ([NSUserDefaults.standardUserDefaults boolForKey:MAPref_ShowUnreadCounts]) {
                appStatusItem.button.title = [NSString stringWithFormat:@"%ld", unreadCount];
            } else {
                appStatusItem.button.title = @"";
            }
            appStatusItem.button.imagePosition = NSImageLeading;
        }];
    }
}

/* handleShowAppInStatusBar
 * Called when MA_Notify_ShowAppInStatusBarChanged is broadcast. Call the common code to
 * add or remove the app icon from the status bar.
 */
-(void)handleShowAppInStatusBar:(NSNotification *)nc
{
    [self showAppInStatusBar];
}

@end
