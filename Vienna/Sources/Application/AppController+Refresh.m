//
//  AppController+Refresh.m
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

#import "AppController+Notifications.h"
#import "RefreshManager.h"
#import "Constants.h"
#import "Preferences.h"
#import "HelperFunctions.h"
#import "Article.h"
#import "Folder.h"
#import "Vienna-Swift.h"

@import os.log;

#define VNA_LOG os_log_create("--", "AppController")

@implementation AppController (Refresh)

- (void)handleCheckFrequencyChange:(NSNotification *)notification
{
    NSInteger frequency = Preferences.standardPreferences.refreshFrequency;
    if (frequency >= 300) {
        [self scheduleRefreshWithFrequency:frequency refreshImmediately:NO];
    } else {
        // The user disabled the automatic refresh.
        self.refreshTimer = nil;
    }
}

/* handleRefreshStatusChange
 * Handle a change of the refresh status.
 */
-(void)handleRefreshStatusChange:(NSNotification *)nc
{
    VNAToggleButtonToolbarItem *item =
        (VNAToggleButtonToolbarItem *)[self toolbarItemWithIdentifier:@"Refresh"];
    if (self.connecting) {
        // Toggle the refresh button
        item.action = @selector(cancelAllRefreshesToolbar:);
        item.state = NSControlStateValueOn;
    } else {
        // Run the auto-expire now
        Preferences * prefs = [Preferences standardPreferences];
        [db purgeArticlesOlderThanTag:prefs.autoExpireDuration];

        // Toggle the refresh button
        item.action = @selector(refreshAllSubscriptions:);
        item.state = NSControlStateValueOff;

        [self showUnreadCountOnApplicationIconAndWindowTitle];

        // Bounce the dock icon for 1 second if the bounce method has been selected.
        NSInteger newUnread = [RefreshManager sharedManager].countOfNewArticles;
        if (newUnread > 0 && ((prefs.newArticlesNotification & VNANewArticlesNotificationBounce) != 0)) {
            [NSApp requestUserAttention:NSInformationalRequest];
        }

        // User notification
        if (newUnread > 0) {
            VNAUserNotificationCenter *center = VNAUserNotificationCenter.current;
            [center getNotificationSettingsWithCompletionHandler:^(VNAUserNotificationSettings *settings) {
                VNAUserNotificationAuthorizationStatus status = settings.authorizationStatus;
                if (status == VNAUserNotificationAuthorizationStatusDenied) {
                    return;
                }

                void (^deliverNotification)(void) = ^{
                    NSString *identifier = UserNotificationContextFetchCompleted;
                    NSString *title = NSLocalizedString(@"New articles retrieved",
                                                        @"Notification title");
                    NSString *body = [NSString stringWithFormat:NSLocalizedString(@"%d new unread articles retrieved",
                                                                                  @"Notification body"),
                                      (int)newUnread];
                    VNAUserNotificationRequest *request =
                        [[VNAUserNotificationRequest alloc] initWithIdentifier:identifier
                                                                         title:title];
                    request.body = body;
                    request.playSound = settings.isSoundEnabled;
                    request.userInfo = @{
                        UserNotificationContextKey: UserNotificationContextFetchCompleted
                    };
                    [center addNotificationRequest:request
                             withCompletionHandler:nil];
                };

                if (status == VNAUserNotificationAuthorizationStatusProvisional ||
                    status == VNAUserNotificationAuthorizationStatusAuthorized) {
                    deliverNotification();
                } else if (status == VNAUserNotificationAuthorizationStatusNotDetermined) {
                    [center requestAuthorizationWithCompletionHandler:^(BOOL granted) {
                        if (granted) {
                            deliverNotification();
                        }
                    }];
                }
            }];
        }
    }
}

// This method is run as a result of -applicationDidFinishLaunching: or by way
// of -handleCheckFrequencyChange: after the user changed the refresh frequency.
- (void)scheduleRefreshWithFrequency:(NSInteger)frequency
                  refreshImmediately:(BOOL)refreshImmediately
{
    NSTimeInterval interval = (NSTimeInterval)frequency;
    if (self.refreshTimer) {
        [self.refreshTimer rescheduleWithInterval:interval
                                  fireImmediately:refreshImmediately];
    } else {
        self.refreshTimer =
            [[VNADispatchTimer alloc] initWithInterval:interval
                                       fireImmediately:refreshImmediately
                                         dispatchQueue:dispatch_get_main_queue()
                                          eventHandler:^{
                if (VNANetworkIsReachable()) {
                    [self refreshAllSubscriptions];
                } else {
                    // the time offset is for allowing network reactivation
                    // after wakeup from sleep
                    [self performSelector:@selector(refreshAllSubscriptions)
                               withObject:nil
                               afterDelay:20.0];
                }
            }];
    }
}

- (void)refreshAllSubscriptions
{
    if (self.connecting) {
        return;
    }

    [RefreshManager.sharedManager refreshSubscriptions:[self.foldersTree folders:0]
                            ignoringSubscriptionStatus:NO];
}

/* refreshAllFolderIcons
 * Get new favicons from all subscriptions.
 */
-(IBAction)refreshAllFolderIcons:(id)sender
{
    os_log_info(VNA_LOG, "Refreshing icons for %lu folders", [self.foldersTree folders:0].count);
    if (!self.connecting) {
        [[RefreshManager sharedManager] refreshFolderIconCacheForSubscriptions:[self.foldersTree folders:0]];
    }
}

/* refreshAllSubscriptions
 * Get new articles from all subscriptions.
 */
-(IBAction)refreshAllSubscriptions:(id)sender
{
    if (self.refreshTimer) {
        [self.refreshTimer fire];
    } else {
        [self refreshAllSubscriptions];
    }
}

-(IBAction)forceRefreshSelectedSubscriptions:(id)sender {
    NSLog(@"Force Refresh");
    [[RefreshManager sharedManager] forceRefreshSubscriptionForFolders:self.foldersTree.selectedFolders];
}

/* refreshSelectedSubscriptions
 * Refresh one or more subscriptions selected from the folders list. The selection we obtain
 * may include non-RSS folders so these have to be trimmed out first.
 */
-(IBAction)refreshSelectedSubscriptions:(id)sender
{
    [[RefreshManager sharedManager] refreshSubscriptions:self.foldersTree.selectedFolders ignoringSubscriptionStatus:YES];
}

/* cancelAllRefreshesToolbar
 * Separate cancel refresh action just for the toolbar.
 */
-(IBAction)cancelAllRefreshesToolbar:(id)sender
{
    [self cancelAllRefreshes:sender];
}

/* cancelAllRefreshes
 * Used to kill all active refresh connections and empty the queue of folders due to
 * be refreshed.
 */
-(IBAction)cancelAllRefreshes:(id)sender
{
    [[RefreshManager sharedManager] cancelAll];
}

@end
