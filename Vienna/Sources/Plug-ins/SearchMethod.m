//
//  SearchMethod.m
//  Vienna
//
//  Created by Michael on 19/02/10.
//  Copyright 2010 Michael G. Stroeck. All rights reserved.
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

#import "SearchMethod.h"

#import "AppController.h"

@implementation SearchMethod

- (instancetype)initWithIdentifier:(NSString *)identifier
                       displayName:(NSString *)displayName
                           handler:(SEL)handler
{
    self = [super init];
    if (self) {
        _identifier = [identifier copy];
        _displayName = [displayName copy];
        _handler = handler;
    }
    return self;
}

+ (SearchMethod *)allArticlesSearchMethod
{
    static SearchMethod *method;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        method = [[SearchMethod alloc] initWithIdentifier:@"articles"
                                              displayName:NSLocalizedString(@"Search all articles",
                                                                            @"Placeholder title of a search field")
                                                  handler:@selector(performAllArticlesSearch)];
    });
    return method;
}

+ (SearchMethod *)searchForFoldersMethod
{
    static SearchMethod *method;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        method = [[SearchMethod alloc] initWithIdentifier:@"folders"
                                              displayName:NSLocalizedString(@"Search for folders",
                                                                            @"Placeholder title of a search field")
                                                  handler:@selector(searchUsingTreeFilter:)];
    });
    return method;
}

+ (SearchMethod *)searchMethodWithIdentifier:(NSString *)identifier
{
    if ([identifier isEqualToString:SearchMethod.searchForFoldersMethod.identifier]) {
        return SearchMethod.searchForFoldersMethod;
    }
    return SearchMethod.allArticlesSearchMethod;
}

@end
