//
//  ArticlesPreferencesViewController.m
//  Vienna
//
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

#import "ArticlesPreferencesViewController.h"

#import "Constants.h"
#import "Preferences.h"

@implementation ArticlesPreferencesViewController {
    IBOutlet NSButtonCell *markReadAfterNext;
    IBOutlet NSButtonCell *markReadAfterDelay;
    IBOutlet NSPopUpButton *expireDuration;
}

- (void)viewDidLoad {
    [NSNotificationCenter.defaultCenter addObserver:self
                                           selector:@selector(handleReloadPreferences:)
                                               name:MA_Notify_PreferenceChange
                                             object:nil];
}

- (void)viewWillAppear {
    [self initializePreferences];
}

#pragma mark - Vienna Preferences

/* handleReloadPreferences
 * This gets called when MA_Notify_PreferencesUpdated is broadcast. Just update the controls values.
 */
-(void)handleReloadPreferences:(NSNotification *)nc
{
    [self initializePreferences];
}

/* initializePreferences
 * Set the preference settings from the user defaults.
 */
-(void)initializePreferences
{
    Preferences * prefs = [Preferences standardPreferences];

    // Set mark read behaviour
    markReadAfterNext.state = prefs.markReadInterval == 0 ? NSControlStateValueOn : NSControlStateValueOff;
    markReadAfterDelay.state = prefs.markReadInterval != 0 ? NSControlStateValueOn : NSControlStateValueOff;

    // Set auto-expire duration
    // Meaning of tag :
    // 0 value disables auto-expire.
    // Increments of 1000 specify months, so 1000 = 1 month, 1001 = 1 month and 1 day…
    [expireDuration selectItemAtIndex:[expireDuration indexOfItemWithTag:prefs.autoExpireDuration]];
}

/* changeMarkReadBehaviour
 * Set the mark read behaviour based on the users selection.
 */
-(IBAction)changeMarkReadBehaviour:(id)sender
{
    float newReadInterval = ([sender selectedCell] == markReadAfterNext) ? 0 : MA_Default_Read_Interval;
    [Preferences standardPreferences].markReadInterval = newReadInterval;
}

/* changeExpireDuration
 * Handle the change to the auto-expire duration.
 */
-(IBAction)changeExpireDuration:(id)sender
{
    NSMenuItem * selectedItem = expireDuration.selectedItem;
    if (selectedItem != nil) {
        [Preferences standardPreferences].autoExpireDuration = selectedItem.tag;
    }
}

/* dealloc
 * Clean up and release resources.
 */
-(void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

@end
