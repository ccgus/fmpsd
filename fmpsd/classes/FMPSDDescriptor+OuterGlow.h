//
//  FMPSDDescriptor+OuterGlow.h
//  fmpsd
//
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import <CoreGraphics/CoreGraphics.h>
#import "FMPSDDescriptor.h"

@class FMPSDGradient;

typedef NS_ENUM(NSInteger, FMPSDGlowTechnique) {
    FMPSDGlowTechniqueSofter = 0,   // 'SfBL'
    FMPSDGlowTechniquePrecise,      // 'PrBL'
};

// Call these methods on the OrGl descriptor returned by FMPSDLayer's -outerGlow.
@interface FMPSDDescriptor (OuterGlow)

@property (nonatomic, readonly) BOOL outerGlowEnabled;

// Photoshop writes a disabled placeholder Outer Glow on layers that have never used one, with "present" set to NO.
// This is NO for those, and YES for a glow that's been added to the layer (even if it's turned off).
@property (nonatomic, readonly) BOOL outerGlowPresent;

@property (nonatomic, readonly) uint32_t outerGlowBlendMode;
@property (nonatomic, readonly) double outerGlowOpacity;  // Percentage (0–100).
@property (nonatomic, readonly) double outerGlowNoise;    // Percentage (0–100).
@property (nonatomic, readonly) double outerGlowSpread;   // Percentage (0–100) of the size that's solid before it fades out.
@property (nonatomic, readonly) double outerGlowSize;     // Pixels.
@property (nonatomic, readonly) double outerGlowRange;    // Percentage (1–100).
@property (nonatomic, readonly) FMPSDGlowTechnique outerGlowTechnique;

// The glow is either a solid color or a gradient. When it's a gradient, outerGlowColor is NULL.
// Converted to sRGB.
@property (nonatomic, readonly) CGColorRef outerGlowColor;

// The gradient's colors are converted to sRGB when read.
@property (nonatomic, readonly) FMPSDGradient *outerGlowGradient;

@end
