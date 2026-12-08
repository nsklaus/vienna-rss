//
//  VNAYouTubeVideo.m
//  Vienna
//

#import "VNAYouTubeVideo.h"

// The <id> of a YouTube feed entry: "yt:video:" followed by the video id
static NSString * const VNAYouTubeVideoGUIDPrefix = @"yt:video:";

static NSString * const VNAYouTubePlayerURL = @"https://www.youtube.com/youtubei/v1/player?prettyPrint=false";

// The player API wants a client name and version, as YouTube's own web page
// sends them. When this version gets too old for YouTube, its answers stop
// carrying the fields read below, and every video is unknown.
static NSString * const VNAYouTubeClientName = @"WEB";
static NSString * const VNAYouTubeClientVersion = @"2.20241126.01.00";

@implementation VNAYouTubeVideo

+ (NSString *)videoIdentifierForGUID:(NSString *)guid
{
    if (![guid hasPrefix:VNAYouTubeVideoGUIDPrefix] || guid.length == VNAYouTubeVideoGUIDPrefix.length) {
        return nil;
    }
    return [guid substringFromIndex:VNAYouTubeVideoGUIDPrefix.length];
}

+ (NSURLRequest *)requestForVideoIdentifier:(NSString *)videoIdentifier
{
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:VNAYouTubePlayerURL]];
    request.HTTPMethod = @"POST";
    request.cachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    NSDictionary *body = @{
        @"context": @{@"client": @{@"clientName": VNAYouTubeClientName, @"clientVersion": VNAYouTubeClientVersion}},
        @"videoId": videoIdentifier,
    };
    request.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:NULL];
    return request;
}

- (instancetype)initWithResponseData:(NSData *)data
{
    self = [super init];
    if (self) {
        _kind = VNAYouTubeVideoKindUnknown;
        id player = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
        if ([player isKindOfClass:[NSDictionary class]]) {
            id lengthSeconds = [player valueForKeyPath:@"videoDetails.lengthSeconds"];
            if ([lengthSeconds isKindOfClass:[NSString class]] || [lengthSeconds isKindOfClass:[NSNumber class]]) {
                _duration = MAX([lengthSeconds integerValue], 0);
            }
            id startTimestamp =
                [player valueForKeyPath:@"microformat.playerMicroformatRenderer.liveBroadcastDetails.startTimestamp"];
            if ([startTimestamp isKindOfClass:[NSString class]]) {
                _startDate = [[[NSISO8601DateFormatter alloc] init] dateFromString:startTimestamp];
            }

            // A video still being processed has no details yet, or no length
            // unless it is a live stream going on: it stays unknown.
            if ([player valueForKeyPath:@"microformat.playerMicroformatRenderer"] != nil) {
                if ([self boolAtKeyPath:@"microformat.playerMicroformatRenderer.isShortsEligible" ofPlayer:player]) {
                    _kind = VNAYouTubeVideoKindShort;
                } else if ([self boolAtKeyPath:@"videoDetails.isUpcoming" ofPlayer:player]) {
                    _kind = VNAYouTubeVideoKindUpcoming;
                } else if (_duration > 0
                           || [self boolAtKeyPath:@"microformat.playerMicroformatRenderer.liveBroadcastDetails.isLiveNow"
                                         ofPlayer:player]) {
                    _kind = VNAYouTubeVideoKindAvailable;
                }
            }
        }
    }
    return self;
}

- (BOOL)boolAtKeyPath:(NSString *)keyPath ofPlayer:(NSDictionary *)player
{
    id value = [player valueForKeyPath:keyPath];
    return [value isKindOfClass:[NSNumber class]] && [value boolValue];
}

@end
