//
//  FMPSDDescriptor+ColorOverlay.m
//  fmpsd
//
//  Created by August Mueller on 10/4/26.
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import "FMPSDDescriptor+ColorOverlay.h"
#import "FMPSD.h"
#import "FMPSDGradient.h"

@implementation FMPSDDescriptor (ColorOverlay)

- (BOOL)colorOverlayEnabled {
    return [[[self attributes] objectForKey:@"enab"] boolValue];
}

- (uint32_t)colorOverlayBlendMode {
    NSString *modeString = [[self attributes] objectForKey:@"Md  "];
    return FMPSDBlendModeFromDescriptorString(modeString);
}

- (double)colorOverlayOpacity {
    
    CGFloat alpha = 1.0;
    if ([[self attributes] objectForKey:@"Opct"]) {
        alpha = [[[self attributes] objectForKey:@"Opct"] doubleValue];
    }
    
    return alpha;
    
}

- (CGColorRef)colorOverlayColor {
    FMPSDDescriptor *colorDesc = [[self attributes] objectForKey:@"Clr "];
    if (!colorDesc || ![colorDesc isKindOfClass:[FMPSDDescriptor class]]) {
        return NULL;
    }

    // The color might be RGB, HSB, CMYK, gray, or Lab (CMYK documents usually store CMYK colors).
    CGFloat rgb[3] = { 0.0, 0.0, 0.0 };
    [FMPSDGradient getSRGB:rgb fromColorDescriptor:colorDesc];
    
    CGFloat components[] = { rgb[0], rgb[1], rgb[2], 1.0 };
    CGColorSpaceRef srgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGColorRef color = CGColorCreate(srgb, components);
    CGColorSpaceRelease(srgb);

    return (__bridge CGColorRef)CFBridgingRelease(color);
}

@end
