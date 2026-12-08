//
//  ActivityViewController.m
//  Vienna
//
//  Copyright 2025 Eitot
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

#import "ActivityViewController.h"

#import "ActivityItem.h"
#import "ActivityLog.h"
#import "ActivityPanelController.h"
#import "Database.h"
#import "NSTableView+Clicks.h"

@interface VNAActivityViewController ()

@property (weak, nonatomic) IBOutlet NSTableView *tableView;
@property (strong, nonatomic) IBOutlet NSArrayController *arrayController;

@property (nonatomic) ActivityLog *activityLog;

@end

@implementation VNAActivityViewController

- (void)viewDidLoad
{
    [super viewDidLoad];

    // Set the activity log.
    self.activityLog = ActivityLog.defaultLog;

    self.tableView.target = self;
    self.tableView.doubleAction = @selector(showFolderForClickedRow:);

    // The array controller keeps the list sorted, as the table's saved sort
    // order says, or by name when there is none, and sorts it again as the
    // statuses change.
    NSArray *sortDescriptors = self.tableView.sortDescriptors;
    if (sortDescriptors.count == 0) {
        sortDescriptors = @[[self.tableView tableColumnWithIdentifier:@"name"].sortDescriptorPrototype];
    }
    self.arrayController.sortDescriptors = sortDescriptors;
    self.arrayController.automaticallyRearrangesObjects = YES;
}

// MARK: Actions

/// Sends a message to the delegate that contains the folder of the
/// double-clicked item.
- (IBAction)showFolderForClickedRow:(id)sender
{
    NSInteger row = self.tableView.vna_doubleClickedRow;
    NSArray<ActivityItem *> *items = self.arrayController.arrangedObjects;
    if (row < 0 || row >= (NSInteger)items.count) {
        return;
    }
    ActivityItem *selectedItem = items[row];
    Folder *folder = [Database.sharedManager folderFromName:selectedItem.name];

    // If no folder could be resolved by name, try a URL.
    if (!folder) {
        folder = [Database.sharedManager folderFromFeedURL:selectedItem.name];
    }

    // Send the folder to the delegate.
    if (folder) {
        ActivityPanelController *windowController = self.view.window.windowController;
        [windowController.delegate activityPanelControllerDidSelectFolder:folder];
    }
}

@end
