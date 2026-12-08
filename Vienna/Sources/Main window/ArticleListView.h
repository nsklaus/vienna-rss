//
//  ArticleListView.h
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

@import Cocoa;

#import "ArticleViewDelegate.h"
#import "MessageListView.h"

@class AppController;
@class Article;
@class ArticleController;
@class VNAFilterBarViewController;

@interface ArticleListView : NSView <ArticleViewDelegate,
                                     MessageListViewDelegate,
                                     NSMenuDelegate,
                                     NSSplitViewDelegate,
                                     NSTableViewDataSource>

- (/*nullable*/ instancetype)initWithCoder:(NSCoder *)coder NS_DESIGNATED_INITIALIZER;

- (instancetype)initWithFrame:(NSRect)frameRect NS_UNAVAILABLE;
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;

@property (weak, nonatomic) AppController *appController;
@property (weak, nonatomic) ArticleController *articleController;

// Public functions
- (void)initialiseArticleView;
-(void)updateVisibleFields;
-(void)saveTableSettings;
-(NSView *)previewView;
-(void)printDocument:(id)sender;
-(void)performFindPanelAction:(NSInteger)tag;
-(void)scrollToArticle:(NSString *)guid;
-(void)refreshFolder:(NSInteger)refreshFlag;
-(void)ensureSelectedArticle;
@property (nonatomic, readonly) NSView *mainView;
@property (readonly, nonatomic) BOOL selectFirstUnreadInFolder;
@property (readonly, nonatomic) BOOL viewNextUnreadInFolder;
@property (nonatomic, readonly) Article *selectedArticle;
@property (readonly, nonatomic) NSArray *markedArticleRange;
@property (readonly, nonatomic) NSArray *itemsForMarkedRange;
@property (readonly, nonatomic) VNAFilterBarViewController *filterBarViewController;

@end
