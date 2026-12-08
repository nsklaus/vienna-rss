//
//  URLRequestExtensions.m
//  Vienna
//
//  Created by Barijaona Ramaholimihaso on 03/08/2018.
//  Copyright © 2018 uk.co.opencommunity. All rights reserved.
//

#import "URLRequestExtensions.h"

// we extend the capabilities of NSMutableURLRequest and store and retrieve specific request data
// by using NSURLProtocol’s class methods propertyForKey:inRequest: and setProperty:forKey:inRequest:
@implementation NSMutableURLRequest (userDict)

-(id)vna_userInfo
{
    return [NSURLProtocol propertyForKey:NSStringFromSelector(@selector(vna_userInfo)) inRequest:self];
}

-(void)vna_setUserInfo:(id)userDict
{
    [NSURLProtocol setProperty:[userDict copy] forKey:NSStringFromSelector(@selector(vna_userInfo)) inRequest:self];
}

@end

// create or extend HTTP body (for "application/x-www-form-urlencoded" content type)
