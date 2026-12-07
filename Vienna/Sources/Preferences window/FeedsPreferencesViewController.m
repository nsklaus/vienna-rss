//
//  FeedsPreferencesViewController.m
//  Vienna
//
//  Created by Joshua Pore on 22/11/2014.
//  Copyright (c) 2014 uk.co.opencommunity. All rights reserved.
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

#import "FeedsPreferencesViewController.h"

#import "Constants.h"
#import "Preferences.h"

@implementation FeedsPreferencesViewController {
    IBOutlet NSPopUpButton *checkFrequency;
    IBOutlet NSButton *checkOnStartUp;
    IBOutlet NSPopUpButton *concurrentDownloads;
    IBOutlet NSButton *markUpdatedAsNew;
    IBOutlet NSButton *rejectYouTubeShorts;
    IBOutlet NSTextField *minimumYouTubeVideoLength;
}

- (void)viewDidLoad {
    NSNotificationCenter * nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(handleReloadPreferences:) name:MA_Notify_CheckFrequencyChange object:nil];
    [nc addObserver:self selector:@selector(handleReloadPreferences:) name:MA_Notify_PreferenceChange object:nil];

    // Whole minutes only
    NSNumberFormatter *minutesFormatter = [[NSNumberFormatter alloc] init];
    minutesFormatter.allowsFloats = NO;
    minutesFormatter.minimum = @0;
    minutesFormatter.maximum = @999;
    minimumYouTubeVideoLength.formatter = minutesFormatter;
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

    // Set the check frequency
    [checkFrequency selectItemAtIndex:[checkFrequency indexOfItemWithTag:prefs.refreshFrequency]];

    // Set check for new articles when starting
    checkOnStartUp.state = prefs.refreshOnStartup ? NSControlStateValueOn : NSControlStateValueOff;

    [concurrentDownloads selectItemWithTitle:[NSString stringWithFormat:@"%lu",(unsigned long)prefs.concurrentDownloads]];

    // Set whether updated articles are considered as new
    markUpdatedAsNew.state = prefs.markUpdatedAsNew ? NSControlStateValueOn : NSControlStateValueOff;

    // Set which YouTube videos are rejected
    rejectYouTubeShorts.state = [prefs boolForKey:MAPref_RejectYouTubeShorts] ? NSControlStateValueOn : NSControlStateValueOff;
    minimumYouTubeVideoLength.integerValue = [prefs integerForKey:MAPref_MinimumYouTubeVideoLength];
}

/* changeCheckFrequency
 * The user changed the connect frequency drop down so save the new value and then
 * tell the main app that it changed.
 */
-(IBAction)changeCheckFrequency:(id)sender
{
    NSInteger newFrequency = checkFrequency.selectedItem.tag;
    [Preferences standardPreferences].refreshFrequency = newFrequency;
}

/* changeCheckOnStartUp
 * Set whether Vienna checks for new articles when it starts.
 */
-(IBAction)changeCheckOnStartUp:(id)sender
{
    [Preferences standardPreferences].refreshOnStartup = [sender state] == NSControlStateValueOn;
}

-(IBAction)changeConcurrentDownloads:(id)sender {
    [Preferences standardPreferences].concurrentDownloads = concurrentDownloads.titleOfSelectedItem.integerValue;
}

/* changeMarkUpdatedAsNew
 * Sets whether Vienna considers updated articles
 * as new ones.
 */
-(IBAction)changeMarkUpdatedAsNew:(id)sender
{
    [Preferences standardPreferences].markUpdatedAsNew = [sender state] == NSControlStateValueOn;
}

/* changeRejectYouTubeShorts
 * Sets whether new YouTube shorts are left out of their feeds.
 */
-(IBAction)changeRejectYouTubeShorts:(id)sender
{
    [[Preferences standardPreferences] setBool:[sender state] == NSControlStateValueOn
                                        forKey:MAPref_RejectYouTubeShorts];
}

/* changeMinimumYouTubeVideoLength
 * Sets the length, in minutes, under which new YouTube videos are left out of
 * their feeds; 0 lets every length through.
 */
-(IBAction)changeMinimumYouTubeVideoLength:(id)sender
{
    [[Preferences standardPreferences] setInteger:MAX([sender integerValue], 0)
                                           forKey:MAPref_MinimumYouTubeVideoLength];
}

/* dealloc
 * Clean up and release resources.
 */
-(void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

@end
