//
//  VNAArticleCellView.m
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

#import "VNAArticleCellView.h"

#import "GeneratedAssetSymbols.h"

static CGFloat const VNAUnreadGutterWidth = 16.0;

@implementation VNAArticleCellView {
    NSImageView *_unreadView;
    NSImageView *_flagView;
    NSImageView *_enclosureView;
    NSTextField *_titleField;
    NSTextField *_detailField;
    NSTextField *_summaryField;
    NSTextField *_linkField;
}

- (instancetype)initWithFrame:(NSRect)frameRect
{
    self = [super initWithFrame:frameRect];
    if (self) {
        _unreadView = [self iconView];
        _flagView = [self iconView];
        _enclosureView = [self iconView];
        _titleField = [self lineField];
        _detailField = [self lineField];
        _summaryField = [self lineField];
        _linkField = [self lineField];
        _detailField.hidden = YES;
        _summaryField.hidden = YES;
        _linkField.hidden = YES;
        _titleField.allowsExpansionToolTips = YES;
        self.textField = _titleField;

        [_flagView setContentHuggingPriority:NSLayoutPriorityRequired
                              forOrientation:NSLayoutConstraintOrientationHorizontal];
        [_enclosureView setContentHuggingPriority:NSLayoutPriorityRequired
                                   forOrientation:NSLayoutConstraintOrientationHorizontal];
        NSStackView *titleLine = [NSStackView stackViewWithViews:@[_titleField, _flagView, _enclosureView]];
        titleLine.spacing = 4.0;

        NSStackView *lines = [NSStackView stackViewWithViews:@[titleLine, _detailField, _summaryField, _linkField]];
        lines.orientation = NSUserInterfaceLayoutOrientationVertical;
        lines.alignment = NSLayoutAttributeLeading;
        lines.spacing = 1.0;
        lines.translatesAutoresizingMaskIntoConstraints = NO;
        _unreadView.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_unreadView];
        [self addSubview:lines];

        [NSLayoutConstraint activateConstraints:@[
            [_unreadView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [_unreadView.widthAnchor constraintEqualToConstant:VNAUnreadGutterWidth],
            [_unreadView.centerYAnchor constraintEqualToAnchor:_titleField.centerYAnchor],
            [lines.leadingAnchor constraintEqualToAnchor:_unreadView.trailingAnchor constant:2.0],
            [lines.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-4.0],
            [lines.topAnchor constraintEqualToAnchor:self.topAnchor constant:3.0],
            [lines.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-3.0],
        ]];
    }
    return self;
}

- (NSImageView *)iconView
{
    NSImageView *view = [NSImageView new];
    view.imageScaling = NSImageScaleProportionallyDown;
    if (@available(macOS 11, *)) {
        view.symbolConfiguration = [NSImageSymbolConfiguration configurationWithScale:NSImageSymbolScaleSmall];
    }
    return view;
}

- (NSTextField *)lineField
{
    NSTextField *field = [NSTextField labelWithString:@""];
    field.lineBreakMode = NSLineBreakByTruncatingTail;
    field.maximumNumberOfLines = 1;
    [field setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                    forOrientation:NSLayoutConstraintOrientationHorizontal];
    return field;
}

// MARK: Content

- (void)setTitleFont:(NSFont *)titleFont otherFont:(NSFont *)otherFont
{
    _titleField.font = titleFont;
    _detailField.font = otherFont;
    _summaryField.font = otherFont;
    _linkField.font = otherFont;
}

- (NSString *)title
{
    return _titleField.stringValue;
}

- (void)setTitle:(NSString *)title
{
    _titleField.stringValue = title != nil ? title : @"";
}

- (NSString *)detail
{
    return _detailField.stringValue;
}

- (void)setDetail:(NSString *)detail
{
    _detailField.stringValue = detail != nil ? detail : @"";
}

- (NSString *)summary
{
    return _summaryField.stringValue;
}

- (void)setSummary:(NSString *)summary
{
    _summaryField.stringValue = summary != nil ? summary : @"";
}

- (NSString *)link
{
    return _linkField.stringValue;
}

- (void)setLink:(NSString *)link
{
    _linkField.stringValue = link != nil ? link : @"";
}

- (void)setShowsDetailLine:(BOOL)showsDetailLine
{
    _showsDetailLine = showsDetailLine;
    _detailField.hidden = !showsDetailLine;
}

- (void)setShowsSummaryLine:(BOOL)showsSummaryLine
{
    _showsSummaryLine = showsSummaryLine;
    _summaryField.hidden = !showsSummaryLine;
}

- (void)setShowsLinkLine:(BOOL)showsLinkLine
{
    _showsLinkLine = showsLinkLine;
    _linkField.hidden = !showsLinkLine;
}

- (void)setShowsUnreadDot:(BOOL)showsUnreadDot
{
    _showsUnreadDot = showsUnreadDot;
    [self updateIcons];
}

- (void)setUnread:(BOOL)unread
{
    _unread = unread;
    [self updateIcons];
    [self updateColors];
}

- (void)setRevised:(BOOL)revised
{
    _revised = revised;
    [self updateIcons];
    [self updateColors];
}

- (void)setFlagged:(BOOL)flagged
{
    _flagged = flagged;
    [self updateIcons];
}

- (void)setHasEnclosure:(BOOL)hasEnclosure
{
    _hasEnclosure = hasEnclosure;
    [self updateIcons];
}

- (void)updateIcons
{
    NSImage *unreadImage = nil;
    if (self.showsUnreadDot && self.isUnread) {
        unreadImage = self.isRevised
            ? [self symbolNamed:@"circlebadge.2.fill" fallback:ACImageNameRevised]
            : [self symbolNamed:@"circlebadge.fill" fallback:ACImageNameUnread];
    }
    _unreadView.image = unreadImage;
    _flagView.image = [self symbolNamed:@"flag.fill" fallback:ACImageNameFlagged];
    _flagView.hidden = !self.isFlagged;
    _enclosureView.image = [self symbolNamed:@"paperclip" fallback:ACImageNameEnclosure];
    _enclosureView.hidden = !self.hasEnclosure;
}

- (NSImage *)symbolNamed:(NSString *)name fallback:(NSImageName)fallback
{
    if (@available(macOS 11, *)) {
        return [NSImage imageWithSystemSymbolName:name accessibilityDescription:nil];
    }
    return [NSImage imageNamed:fallback];
}

// MARK: Selection

// On an emphasized selection the colored text and icons give way to the
// system's label colors and plain template icons, which the selection
// draws in white; the secondary lines keep their dimmed color.
- (void)setBackgroundStyle:(NSBackgroundStyle)backgroundStyle
{
    [super setBackgroundStyle:backgroundStyle];
    for (NSControl *control in @[_unreadView, _flagView, _enclosureView,
                                 _titleField, _detailField, _summaryField, _linkField]) {
        control.cell.backgroundStyle = backgroundStyle;
    }
    [self updateColors];
}

- (void)updateColors
{
    BOOL emphasized = self.backgroundStyle == NSBackgroundStyleEmphasized;

    if (self.isUnread) {
        _titleField.textColor = emphasized ? NSColor.labelColor : NSColor.controlAccentColor;
    } else {
        _titleField.textColor = NSColor.secondaryLabelColor;
    }
    _detailField.textColor = NSColor.secondaryLabelColor;
    _summaryField.textColor = emphasized ? NSColor.labelColor : NSColor.systemBlueColor;
    _linkField.textColor = emphasized ? NSColor.labelColor : NSColor.systemBlueColor;

    if (@available(macOS 10.14, *)) {
        NSColor *dotColor = self.isRevised ? NSColor.systemGreenColor : NSColor.controlAccentColor;
        _unreadView.contentTintColor = emphasized ? nil : dotColor;
        _flagView.contentTintColor = emphasized ? nil : NSColor.systemOrangeColor;
    }
}

@end
