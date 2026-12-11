//
//  FMPSDDescriptor+InnerGlow.h
//  fmpsd
//
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import <CoreGraphics/CoreGraphics.h>
#import "FMPSDDescriptor.h"
#import "FMPSDDescriptor+OuterGlow.h"

@class FMPSDGradient;

typedef NS_ENUM(NSInteger, FMPSDInnerGlowSource) {
    FMPSDInnerGlowSourceEdge = 0,   // 'SrcE', glows in from the edges.
    FMPSDInnerGlowSourceCenter,     // 'SrcC', glows out from the center, fading toward the edges.
};

// Call these methods on the IrGl descriptor returned by FMPSDLayer's -innerGlow.
@interface FMPSDDescriptor (InnerGlow)

@property (nonatomic, readonly) BOOL innerGlowEnabled;

// Photoshop writes a disabled placeholder Inner Glow on layers that have never used one, with "present" set to NO.
// This is NO for those, and YES for a glow that's been added to the layer (even if it's turned off).
@property (nonatomic, readonly) BOOL innerGlowPresent;

@property (nonatomic, readonly) uint32_t innerGlowBlendMode;
@property (nonatomic, readonly) double innerGlowOpacity;  // Percentage (0–100).
@property (nonatomic, readonly) double innerGlowNoise;    // Percentage (0–100).
@property (nonatomic, readonly) double innerGlowChoke;    // Percentage (0–100) of the size that's solid before it fades out.
@property (nonatomic, readonly) double innerGlowSize;     // Pixels.
@property (nonatomic, readonly) double innerGlowRange;    // Percentage (1–100).
@property (nonatomic, readonly) FMPSDGlowTechnique innerGlowTechnique;
@property (nonatomic, readonly) FMPSDInnerGlowSource innerGlowSource;

// The glow is either a solid color or a gradient. When it's a gradient, innerGlowColor is NULL.
// Converted to sRGB.
@property (nonatomic, readonly) CGColorRef innerGlowColor;

// The gradient's colors are converted to sRGB when read.
@property (nonatomic, readonly) FMPSDGradient *innerGlowGradient;

@end
