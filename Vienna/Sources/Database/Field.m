//
//  Field.m
//  Vienna
//
//  Created by Steve on Mon Mar 22 2004.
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

#import "Field.h"

@implementation Field

// MARK: Initialization

- (instancetype)initWithName:(NSString *)name
                        type:(VNAFieldType)type
                    sqlField:(NSString *)sqlField
                 displayName:(NSString *)displayName
                     visible:(BOOL)isVisible
        customizationOptions:(VNAFieldCustomizationOptions)customizationOptions
{
    self = [super init];
    if (self) {
        _name = [name copy];
        _type = type;
        _sqlField = [sqlField copy];
        _displayName = [displayName copy];
        _visible = isVisible;
        _customizationOptions = customizationOptions;
    }
    return self;
}

- (instancetype)initWithName:(NSString *)name
                        type:(VNAFieldType)type
                    sqlField:(NSString *)sqlField
{
    self = [super init];
    if (self) {
        _name = [name copy];
        _type = type;
        _sqlField = [sqlField copy];
    }
    return self;
}

// MARK: Overrides

- (NSString *)description
{
    return [NSString stringWithFormat:@"('%@', displayName='%@', sqlField='%@'"
                                       ", visible=%d"
                                       ", customizationOptions=%lu)",
                                      self.name, self.displayName,
                                      self.sqlField,
                                      self.isVisible, self.customizationOptions];
}

@end
