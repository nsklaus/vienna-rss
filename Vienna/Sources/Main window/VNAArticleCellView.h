//
//  VNAArticleCellView.h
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

@import Cocoa;

NS_ASSUME_NONNULL_BEGIN

/// One row of the article list: the unread dot in a leading gutter, then the
/// title (with the flag and enclosure icons after it) and, below it, the
/// optional detail, summary and link lines. Which lines are shown depends on
/// the fields shown in the list, not on the article, so every row has the
/// same height.
@interface VNAArticleCellView : NSTableCellView

- (instancetype)initWithFrame:(NSRect)frameRect NS_DESIGNATED_INITIALIZER;
- (nullable instancetype)initWithCoder:(NSCoder *)coder NS_UNAVAILABLE;

@property (nonatomic) BOOL showsUnreadDot;
@property (nonatomic) BOOL showsDetailLine;
@property (nonatomic) BOOL showsSummaryLine;
@property (nonatomic) BOOL showsLinkLine;
@property (nonatomic, getter=isUnread) BOOL unread;
@property (nonatomic, getter=isRevised) BOOL revised;
@property (nonatomic, getter=isFlagged) BOOL flagged;
@property (nonatomic) BOOL hasEnclosure;

/// The text of each line, kept by its label; nil shows an empty line.
@property (nonatomic, copy, null_resettable) NSString *title;
@property (nonatomic, copy, null_resettable) NSString *detail;
@property (nonatomic, copy, null_resettable) NSString *summary;
@property (nonatomic, copy, null_resettable) NSString *link;

/// The title takes the first font, the other lines the second.
- (void)setTitleFont:(NSFont *)titleFont otherFont:(NSFont *)otherFont;

@end

NS_ASSUME_NONNULL_END
