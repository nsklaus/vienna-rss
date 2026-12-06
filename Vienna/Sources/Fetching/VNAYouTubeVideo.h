//
//  VNAYouTubeVideo.h
//  Vienna
//
//  What YouTube says about a video of a feed: whether it is a short, whether
//  it is a live stream or premiere that has not started yet, when it started,
//  and how long it lasts. Read from YouTube's player API, which needs no key.
//

@import Foundation;

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, VNAYouTubeVideoKind) {
    VNAYouTubeVideoKindAvailable = 0, // can be watched, or YouTube could not be read
    VNAYouTubeVideoKindShort,
    VNAYouTubeVideoKindUpcoming,
};

@interface VNAYouTubeVideo : NSObject

/// The video id of a YouTube feed entry, from its guid ("yt:video:<id>"),
/// or nil for an entry that is not a YouTube video.
+ (nullable NSString *)videoIdentifierForGUID:(NSString *)guid;

/// The request that asks YouTube about the video.
+ (NSURLRequest *)requestForVideoIdentifier:(NSString *)videoIdentifier;

/// Reads YouTube's answer; nil data or an unreadable answer gives an
/// available video, so that a change on YouTube's side lets videos through.
- (instancetype)initWithResponseData:(nullable NSData *)data NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;

@property (readonly, nonatomic) VNAYouTubeVideoKind kind;

/// When a live stream or premiere started (or is scheduled to start).
@property (readonly, nullable, nonatomic) NSDate *startDate;

/// The length of the video in seconds; 0 when YouTube does not give it, as for
/// a live stream still going on.
@property (readonly, nonatomic) NSInteger duration;

@end

NS_ASSUME_NONNULL_END
