//
//  FMPSDDescriptor+Satin.h
//  fmpsd
//
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import <CoreGraphics/CoreGraphics.h>
#import "FMPSDDescriptor.h"

// Call these methods on the ChFX descriptor returned by FMPSDLayer's -satin.
@interface FMPSDDescriptor (Satin)

@property (nonatomic, readonly) BOOL satinEnabled;

// Photoshop writes a disabled placeholder Satin on layers that have never used one, with "present" set to NO.
// This is NO for those, and YES for a satin that's been added to the layer (even if it's turned off).
@property (nonatomic, readonly) BOOL satinPresent;

@property (nonatomic, readonly) uint32_t satinBlendMode;
@property (nonatomic, readonly) double satinOpacity;   // Percentage (0–100).
@property (nonatomic, readonly) double satinAngle;     // Degrees.
@property (nonatomic, readonly) double satinDistance;  // Pixels.
@property (nonatomic, readonly) double satinSize;      // Pixels.
@property (nonatomic, readonly) BOOL satinInvert;
@property (nonatomic, readonly) BOOL satinAntiAliased;

// Converted to sRGB.
@property (nonatomic, readonly) CGColorRef satinColor;

// The contour's points, in order, each a dictionary with "x" and "y" (0–255) and "corner" (a BOOL, YES where the curve
// has a corner instead of being smooth). A straight line from (0, 0) to (255, 255) when the file doesn't have one.
@property (nonatomic, readonly) NSArray<NSDictionary *> *satinContourPoints;

@end
