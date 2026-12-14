//
//  FMPSDDescriptor+Satin.m
//  fmpsd
//
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import "FMPSDDescriptor+Satin.h"
#import "FMPSD.h"
#import "FMPSDGradient.h"

static double FMPSDSatinDouble(NSDictionary *atts, NSString *key, double defaultValue) {
    
    id v = [atts objectForKey:key];
    
    if ([v isKindOfClass:[NSNumber class]]) {
        return [v doubleValue];
    }
    
    return defaultValue;
}

@implementation FMPSDDescriptor (Satin)

- (BOOL)satinEnabled {
    return [[[self attributes] objectForKey:@"enab"] boolValue];
}

- (BOOL)satinPresent {
    
    NSNumber *present = [[self attributes] objectForKey:@"present"];
    
    // Older files don't have the key, and only store the effects that were used.
    if (!present) {
        return YES;
    }
    
    return [present boolValue];
}

- (uint32_t)satinBlendMode {
    NSString *modeString = [[self attributes] objectForKey:@"Md  "];
    return FMPSDBlendModeFromDescriptorString(modeString);
}

// The defaults are Photoshop's.
- (double)satinOpacity {
    return FMPSDSatinDouble([self attributes], @"Opct", 50.0);
}

- (double)satinAngle {
    return FMPSDSatinDouble([self attributes], @"lagl", 19.0);
}

- (double)satinDistance {
    return FMPSDSatinDouble([self attributes], @"Dstn", 11.0);
}

- (double)satinSize {
    return FMPSDSatinDouble([self attributes], @"blur", 14.0);
}

- (BOOL)satinInvert {
    
    NSNumber *invert = [[self attributes] objectForKey:@"Invr"];
    
    return invert ? [invert boolValue] : YES;
}

- (BOOL)satinAntiAliased {
    return [[[self attributes] objectForKey:@"AntA"] boolValue];
}

- (CGColorRef)satinColor {
    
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

- (NSArray<NSDictionary *> *)satinContourPoints {
    return [self contourPointsForKey:@"MpgS"];
}

@end
