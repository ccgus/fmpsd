//
//  FMPSDDescriptor+Stroke.h
//  fmpsd
//
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import <CoreGraphics/CoreGraphics.h>
#import "FMPSDDescriptor.h"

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

@end
