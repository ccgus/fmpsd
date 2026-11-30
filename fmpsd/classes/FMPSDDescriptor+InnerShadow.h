//
//  FMPSDDescriptor+InnerShadow.h
//  fmpsd
//
//  Created by August Mueller on 11/30/26.
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import <CoreGraphics/CoreGraphics.h>
#import "FMPSDDescriptor.h"

// Category on FMPSDDescriptor for accessing inner shadow properties.
// These methods are intended to be called on an IrSh descriptor obtained
// from FMPSDLayer's -innerShadow method.

@interface FMPSDDescriptor (InnerShadow)

@property (nonatomic, readonly) BOOL innerShadowEnabled;
@property (nonatomic, readonly) uint32_t innerShadowBlendMode;
@property (nonatomic, readonly) double innerShadowOpacity; // Percentage (0–100).
@property (nonatomic, readonly) BOOL innerShadowUsesGlobalLight;
@property (nonatomic, readonly) double innerShadowAngle; // Uses global light angle when innerShadowUsesGlobalLight is YES.
@property (nonatomic, readonly) double innerShadowDistance;
@property (nonatomic, readonly) double innerShadowChoke;
@property (nonatomic, readonly) double innerShadowSize;
@property (nonatomic, readonly) CGColorRef innerShadowColor;

@end
