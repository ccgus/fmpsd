//
//  FMPSDDescriptor+PatternOverlay.h
//  fmpsd
//
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import <CoreGraphics/CoreGraphics.h>
#import "FMPSDDescriptor.h"

@class FMPSDPattern;

// Call these methods on the patternFill descriptor returned by FMPSDLayer's -patternOverlay.
@interface FMPSDDescriptor (PatternOverlay)

@property (nonatomic, readonly) BOOL patternOverlayEnabled;

// Photoshop writes a disabled placeholder Pattern Overlay on layers that have never used one, with "present" set to NO.
// This is NO for those, and YES for a pattern overlay that's been added to the layer (even if it's turned off).
@property (nonatomic, readonly) BOOL patternOverlayPresent;

@property (nonatomic, readonly) uint32_t patternOverlayBlendMode;
@property (nonatomic, readonly) double patternOverlayOpacity;   // Percentage (0–100).
@property (nonatomic, readonly) double patternOverlayScale;     // Percentage.

// Link with Layer. Photoshop moves the pattern with the layer when it's on.
@property (nonatomic, readonly) BOOL patternOverlayLinkedWithLayer;

// Where the pattern's origin is, in pixels from the document's top left corner.
@property (nonatomic, readonly) CGPoint patternOverlayPhase;

@property (nonatomic, readonly) NSString *patternOverlayPatternName;
@property (nonatomic, readonly) NSString *patternOverlayPatternIdentifier;

// The pattern from the document, or nil if it doesn't have it.
@property (nonatomic, readonly) FMPSDPattern *patternOverlayPattern;

@end
