//
//  FMPSDDescriptor+GradientOverlay.h
//  fmpsd
//
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import <CoreGraphics/CoreGraphics.h>
#import "FMPSDDescriptor.h"

@class FMPSDGradient;

typedef NS_ENUM(NSInteger, FMPSDGradientOverlayStyle) {
    FMPSDGradientOverlayStyleLinear = 0, // 'Lnr '
    FMPSDGradientOverlayStyleRadial,     // 'Rdl '
    FMPSDGradientOverlayStyleAngle,      // 'Angl'
    FMPSDGradientOverlayStyleReflected,  // 'Rflc'
    FMPSDGradientOverlayStyleDiamond,    // 'Dmnd'
    FMPSDGradientOverlayStyleShapeBurst, // 'shapeburst', which only strokes have.
};

// Call these methods on the GrFl descriptor returned by FMPSDLayer's -gradientOverlay.
@interface FMPSDDescriptor (GradientOverlay)

@property (nonatomic, readonly) BOOL gradientOverlayEnabled;
@property (nonatomic, readonly) uint32_t gradientOverlayBlendMode;
@property (nonatomic, readonly) double gradientOverlayOpacity; // Percentage (0–100).

// The gradient's colors are converted to sRGB when read, so RGB, HSB, CMYK, gray, and Lab stops all work.
@property (nonatomic, readonly) FMPSDGradient *gradientOverlayGradient;

@property (nonatomic, readonly) FMPSDGradientOverlayStyle gradientOverlayStyle;
@property (nonatomic, readonly) double gradientOverlayAngle;          // Degrees, counter clockwise from pointing right.
@property (nonatomic, readonly) double gradientOverlayScale;          // 1.0 is 100%.
@property (nonatomic, readonly) BOOL gradientOverlayReversed;
@property (nonatomic, readonly) BOOL gradientOverlayAlignedWithLayer; // NO means the gradient is sized to the canvas.
@property (nonatomic, readonly) CGPoint gradientOverlayOffset;        // A fraction of the layer's (or canvas's) size, y is up.

@end
