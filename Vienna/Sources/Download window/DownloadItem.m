//
//  DownloadItem.m
//  Vienna
//
//  Created by Steve on 10/7/05.
//  Copyright (c) 2004-2005 Steve Palmer. All rights reserved.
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

#import "DownloadItem.h"

@import UniformTypeIdentifiers;

static NSString * const VNACodingKeyFilename = @"filename";
static NSString * const VNACodingKeySize = @"size";

@interface DownloadItem ()

@property (readwrite, nonatomic) NSImage *image;

@end

@implementation DownloadItem

- (void)setFilename:(NSString *)filename
{
    _filename = [filename copy];

    // Force the image to be recached.
    self.image = nil;
}

- (NSImage *)image
{
    if (!_image) {
        NSString *extension = self.filename.pathExtension;
        UTType *contentType = [UTType typeWithFilenameExtension:extension];
        _image = [NSWorkspace.sharedWorkspace iconForContentType:contentType];
        if (!_image.valid) {
            _image = nil;
        } else {
            _image.size = NSMakeSize(32, 32);
        }
    }
    return [_image copy];
}

// MARK: - NSSecureCoding

+ (BOOL)supportsSecureCoding
{
    return YES;
}

- (instancetype)initWithCoder:(NSCoder *)coder
{
    self = [self init];

    if (self) {
        _filename = [coder decodeObjectOfClass:[NSString class]
                                        forKey:VNACodingKeyFilename];
        _size = [coder decodeInt64ForKey:VNACodingKeySize];
        _state = DownloadStateCompleted;
    }

    return self;
}

- (void)encodeWithCoder:(NSCoder *)coder
{
    [coder encodeObject:self.filename forKey:VNACodingKeyFilename];
    [coder encodeInt64:self.size forKey:VNACodingKeySize];
}

@end
