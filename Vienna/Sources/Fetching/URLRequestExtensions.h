//
//  URLRequestExtensions.h
//  Vienna
//
//  Created by Barijaona Ramaholimihaso on 03/08/2018.
//  Copyright © 2018 uk.co.opencommunity. All rights reserved.
//

@import Foundation;

NS_ASSUME_NONNULL_BEGIN

// category of NSMutableURLRequest for adding properties with getter and setter
@interface NSMutableURLRequest (userDict)

@property (setter=vna_setUserInfo:, copy, nullable) id vna_userInfo;

@end

NS_ASSUME_NONNULL_END
