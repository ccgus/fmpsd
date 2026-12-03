//
//  FMPSDDescriptor+InnerShadow.m
//  fmpsd
//
//  Created by August Mueller on 11/30/26.
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import "FMPSDDescriptor+InnerShadow.h"
#import "FMPSD.h"

@implementation FMPSDDescriptor (InnerShadow)

- (BOOL)innerShadowEnabled {
    return [[[self attributes] objectForKey:@"enab"] boolValue];
}

- (uint32_t)innerShadowBlendMode {
    NSString *modeString = [[self attributes] objectForKey:@"Md  "];
    return FMPSDBlendModeFromDescriptorString(modeString);
}

- (double)innerShadowOpacity {
    return [[[self attributes] objectForKey:@"Opct"] doubleValue];
}

- (BOOL)innerShadowUsesGlobalLight {
    return [[[self attributes] objectForKey:@"uglg"] boolValue];
}

- (double)innerShadowAngle {
    if ([self innerShadowUsesGlobalLight] && [self psd]) {
        return [[self psd] globalLightAngle];
    }
    return [[[self attributes] objectForKey:@"lagl"] doubleValue];
}

- (double)innerShadowDistance {
    return [[[self attributes] objectForKey:@"Dstn"] doubleValue];
}

- (double)innerShadowChoke {
    return [[[self attributes] objectForKey:@"Ckmt"] doubleValue];
}

- (double)innerShadowSize {
    return [[[self attributes] objectForKey:@"blur"] doubleValue];
}

- (CGColorRef)innerShadowColor {
    FMPSDDescriptor *colorDesc = [[self attributes] objectForKey:@"Clr "];
    if (!colorDesc || ![colorDesc isKindOfClass:[FMPSDDescriptor class]]) {
        return NULL;
    }

    double r = [[colorDesc psd] encodedColorComponent:[[[colorDesc attributes] objectForKey:@"Rd  "] doubleValue] / 255.0];
    double g = [[colorDesc psd] encodedColorComponent:[[[colorDesc attributes] objectForKey:@"Grn "] doubleValue] / 255.0];
    double b = [[colorDesc psd] encodedColorComponent:[[[colorDesc attributes] objectForKey:@"Bl  "] doubleValue] / 255.0];

    CGFloat components[] = { r, g, b, 1.0 };
    CGColorSpaceRef srgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGColorRef color = CGColorCreate(srgb, components);
    CGColorSpaceRelease(srgb);

    return (__bridge CGColorRef)CFBridgingRelease(color);
}

@end
