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

@import Foundation;

NS_ASSUME_NONNULL_BEGIN

/// One of the two searches of the search field: articles or folders. The
/// preferences keep only its identifier.
@interface SearchMethod : NSObject

- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;

/// "Search all articles".
@property (class, readonly, nonatomic) SearchMethod *allArticlesSearchMethod;

/// "Search for folders".
@property (class, readonly, nonatomic) SearchMethod *searchForFoldersMethod;

/// The method with this identifier; "Search all articles" if none has it.
+ (SearchMethod *)searchMethodWithIdentifier:(nullable NSString *)identifier;

@property (readonly, nonatomic) NSString *identifier;
@property (readonly, nonatomic) NSString *displayName;
@property (readonly, nonatomic) SEL handler;

@end

NS_ASSUME_NONNULL_END
