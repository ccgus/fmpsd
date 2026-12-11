//
//  FMPSDDescriptor+OuterGlow.m
//  fmpsd
//
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import "FMPSDDescriptor+OuterGlow.h"
#import "FMPSD.h"
#import "FMPSDGradient.h"

// This lives in FMPSDGradient.m.
@interface FMPSDGradient (FMPSDOuterGlowPrivate)
- (void)loadDescriptor:(FMPSDDescriptor*)grad;
@end

static double FMPSDOuterGlowDouble(NSDictionary *atts, NSString *key, double defaultValue) {

    id v = [atts objectForKey:key];

    if ([v isKindOfClass:[NSNumber class]]) {
        return [v doubleValue];
    }

    return defaultValue;
}

@implementation FMPSDDescriptor (OuterGlow)

- (BOOL)outerGlowEnabled {
    return [[[self attributes] objectForKey:@"enab"] boolValue];
}

- (BOOL)outerGlowPresent {
    
    NSNumber *present = [[self attributes] objectForKey:@"present"];
    
    // Older files don't have the key, and only store the effects that were used.
    if (!present) {
        return YES;
    }
    
    return [present boolValue];
}

- (uint32_t)outerGlowBlendMode {
    NSString *modeString = [[self attributes] objectForKey:@"Md  "];
    return FMPSDBlendModeFromDescriptorString(modeString);
}

// The defaults are Photoshop's.
- (double)outerGlowOpacity {
    return FMPSDOuterGlowDouble([self attributes], @"Opct", 75.0);
}

- (double)outerGlowNoise {
    return FMPSDOuterGlowDouble([self attributes], @"Nose", 0.0);
}

- (double)outerGlowSpread {
    return FMPSDOuterGlowDouble([self attributes], @"Ckmt", 0.0);
}

- (double)outerGlowSize {
    return FMPSDOuterGlowDouble([self attributes], @"blur", 5.0);
}

- (double)outerGlowRange {
    return FMPSDOuterGlowDouble([self attributes], @"Inpr", 50.0);
}

- (FMPSDGlowTechnique)outerGlowTechnique {

    NSString *technique = [[[[self attributes] objectForKey:@"GlwT"] description] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];

    if ([technique isEqualToString:@"PrBL"]) {
        return FMPSDGlowTechniquePrecise;
    }

    return FMPSDGlowTechniqueSofter;
}

- (CGColorRef)outerGlowColor {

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

- (FMPSDGradient *)outerGlowGradient {

    FMPSDDescriptor *grad = [[self attributes] objectForKey:@"Grad"];
    if (![grad isKindOfClass:[FMPSDDescriptor class]]) {
        return nil;
    }

    FMPSDGradient *gradient = [FMPSDGradient new];
    [gradient loadDescriptor:grad];

    return gradient;
}

@end
