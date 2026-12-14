//
//  FMPSDDescriptor+Stroke.h
//  fmpsd
//
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import <CoreGraphics/CoreGraphics.h>
#import "FMPSDDescriptor.h"
#import "FMPSDDescriptor+GradientOverlay.h"

@class FMPSDPattern;

@class FMPSDGradient;

typedef NS_ENUM(NSInteger, FMPSDStrokePosition) {
    FMPSDStrokePositionOutside = 0, // 'OutF'
    FMPSDStrokePositionInside,      // 'InsF'
    FMPSDStrokePositionCenter,      // 'CtrF'
};

typedef NS_ENUM(NSInteger, FMPSDStrokeFillType) {
    FMPSDStrokeFillTypeColor = 0,   // 'SClr'
    FMPSDStrokeFillTypeGradient,    // 'GrFl'
    FMPSDStrokeFillTypePattern,     // 'Ptrn'
};

// Call these methods on the FrFX descriptor returned by FMPSDLayer's -stroke.
@interface FMPSDDescriptor (Stroke)

@property (nonatomic, readonly) BOOL strokeEnabled;
@property (nonatomic, readonly) uint32_t strokeBlendMode;
@property (nonatomic, readonly) double strokeOpacity; // Percentage (0–100).
@property (nonatomic, readonly) double strokeSize;    // Pixels.
@property (nonatomic, readonly) FMPSDStrokePosition strokePosition;
@property (nonatomic, readonly) FMPSDStrokeFillType strokeFillType;

// For FMPSDStrokeFillTypeColor. Converted to sRGB.
@property (nonatomic, readonly) CGColorRef strokeColor;

// For FMPSDStrokeFillTypeGradient. The gradient's colors are converted to sRGB when read.
@property (nonatomic, readonly) FMPSDGradient *strokeGradient;

// The rest of a gradient stroke's settings, stored like a Gradient Overlay's (see FMPSDDescriptor+GradientOverlay.h).
// Only strokes can be FMPSDGradientOverlayStyleShapeBurst, which runs across the stroke from its outer edge to its
// inner edge.
@property (nonatomic, readonly) FMPSDGradientOverlayStyle strokeGradientStyle;
@property (nonatomic, readonly) double strokeGradientAngle;          // Degrees, counter clockwise from pointing right.
@property (nonatomic, readonly) double strokeGradientScale;          // 1.0 is 100%.
@property (nonatomic, readonly) BOOL strokeGradientReversed;
@property (nonatomic, readonly) BOOL strokeGradientAlignedWithLayer; // NO means the gradient is sized to the canvas.
@property (nonatomic, readonly) CGPoint strokeGradientOffset;        // A fraction of the layer's (or canvas's) size, y is up.

// For FMPSDStrokeFillTypePattern. Like a Pattern Overlay's (see FMPSDDescriptor+PatternOverlay.h): the pattern from the
// document (nil if it doesn't have it), its scale as a percentage, and where its origin is, in pixels from the
// document's top left corner.
@property (nonatomic, readonly) FMPSDPattern *strokePattern;
@property (nonatomic, readonly) NSString *strokePatternName;
@property (nonatomic, readonly) double strokePatternScale;
@property (nonatomic, readonly) CGPoint strokePatternPhase;

@end
