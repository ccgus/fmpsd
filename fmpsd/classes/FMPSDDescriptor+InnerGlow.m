//
//  FMPSDDescriptor+InnerGlow.m
//  fmpsd
//
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import "FMPSDDescriptor+InnerGlow.h"
#import "FMPSD.h"
#import "FMPSDGradient.h"

// This lives in FMPSDGradient.m.
@interface FMPSDGradient (FMPSDInnerGlowPrivate)
- (void)loadDescriptor:(FMPSDDescriptor*)grad;
@end

static double FMPSDInnerGlowDouble(NSDictionary *atts, NSString *key, double defaultValue) {

    id v = [atts objectForKey:key];

    if ([v isKindOfClass:[NSNumber class]]) {
        return [v doubleValue];
    }

    return defaultValue;
}

@implementation FMPSDDescriptor (InnerGlow)

- (BOOL)innerGlowEnabled {
    return [[[self attributes] objectForKey:@"enab"] boolValue];
}

- (BOOL)innerGlowPresent {
    
    NSNumber *present = [[self attributes] objectForKey:@"present"];
    
    // Older files don't have the key, and only store the effects that were used.
    if (!present) {
        return YES;
    }
    
    return [present boolValue];
}

- (uint32_t)innerGlowBlendMode {
    NSString *modeString = [[self attributes] objectForKey:@"Md  "];
    return FMPSDBlendModeFromDescriptorString(modeString);
}

// The defaults are Photoshop's.
- (double)innerGlowOpacity {
    return FMPSDInnerGlowDouble([self attributes], @"Opct", 75.0);
}

- (double)innerGlowNoise {
    return FMPSDInnerGlowDouble([self attributes], @"Nose", 0.0);
}

- (double)innerGlowChoke {
    return FMPSDInnerGlowDouble([self attributes], @"Ckmt", 0.0);
}

- (double)innerGlowSize {
    return FMPSDInnerGlowDouble([self attributes], @"blur", 5.0);
}

- (double)innerGlowRange {
    return FMPSDInnerGlowDouble([self attributes], @"Inpr", 50.0);
}

- (FMPSDGlowTechnique)innerGlowTechnique {

    NSString *technique = [[[[self attributes] objectForKey:@"GlwT"] description] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];

    if ([technique isEqualToString:@"PrBL"]) {
        return FMPSDGlowTechniquePrecise;
    }

    return FMPSDGlowTechniqueSofter;
}

- (FMPSDInnerGlowSource)innerGlowSource {

    NSString *source = [[[[self attributes] objectForKey:@"glwS"] description] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];

    if ([source isEqualToString:@"SrcC"]) {
        return FMPSDInnerGlowSourceCenter;
    }

    return FMPSDInnerGlowSourceEdge;
}

- (CGColorRef)innerGlowColor {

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

- (FMPSDGradient *)innerGlowGradient {

    FMPSDDescriptor *grad = [[self attributes] objectForKey:@"Grad"];
    if (![grad isKindOfClass:[FMPSDDescriptor class]]) {
        return nil;
    }

    FMPSDGradient *gradient = [FMPSDGradient new];
    [gradient loadDescriptor:grad];

    return gradient;
}

@end
