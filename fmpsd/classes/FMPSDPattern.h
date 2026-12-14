//
//  FMPSDPattern.h
//  fmpsd
//
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

@class FMPSD;
@class FMPSDStream;

// A pattern from a document's 'Patt', 'Pat2' or 'Pat3' block, which layer effects (Pattern Overlay, a stroke's pattern
// fill, a bevel's texture) refer to by identifier.
@interface FMPSDPattern : NSObject

@property (weak) FMPSD *psd;
@property (strong) NSString *name;
@property (strong) NSString *identifier;
@property (assign) CGSize size;

// The pattern's pixels, in the document's color space. NULL when the pattern's mode or depth isn't supported.
@property (nonatomic, readonly) CGImageRef image;

// Reads the patterns in a block of the given length, starting at the stream's location. Patterns that can't be read are
// skipped. Leaves the stream anywhere in the block.
+ (NSArray<FMPSDPattern *> *)patternsFromStream:(FMPSDStream *)stream length:(uint64_t)length psd:(FMPSD *)psd;

@end
