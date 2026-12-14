//
//  FMPSDDescriptor+Bevel.m
//  fmpsd
//
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import "FMPSDDescriptor+Bevel.h"
#import "FMPSD.h"
#import "FMPSDGradient.h"

static double FMPSDBevelDouble(NSDictionary *atts, NSString *key, double defaultValue) {
    
    id v = [atts objectForKey:key];
    
    if ([v isKindOfClass:[NSNumber class]]) {
        return [v doubleValue];
    }
    
    return defaultValue;
}

static NSString *FMPSDBevelEnum(NSDictionary *atts, NSString *key) {
    return [[[atts objectForKey:key] description] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
}

static CGColorRef FMPSDBevelColor(NSDictionary *atts, NSString *key, CGFloat defaultGray) {
    
    CGFloat rgb[3] = { defaultGray, defaultGray, defaultGray };
    
    FMPSDDescriptor *colorDesc = [atts objectForKey:key];
    if ([colorDesc isKindOfClass:[FMPSDDescriptor class]]) {
        // The color might be RGB, HSB, CMYK, gray, or Lab (CMYK documents usually store CMYK colors).
        [FMPSDGradient getSRGB:rgb fromColorDescriptor:colorDesc];
    }
    
    CGFloat components[] = { rgb[0], rgb[1], rgb[2], 1.0 };
    CGColorSpaceRef srgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGColorRef color = CGColorCreate(srgb, components);
    CGColorSpaceRelease(srgb);
    
    return (__bridge CGColorRef)CFBridgingRelease(color);
}

@implementation FMPSDDescriptor (Bevel)

- (BOOL)bevelEnabled {
    return [[[self attributes] objectForKey:@"enab"] boolValue];
}

- (BOOL)bevelPresent {
    
    NSNumber *present = [[self attributes] objectForKey:@"present"];
    
    // Older files don't have the key, and only store the effects that were used.
    if (!present) {
        return YES;
    }
    
    return [present boolValue];
}

- (FMPSDBevelStyle)bevelStyle {
    
    NSString *style = FMPSDBevelEnum([self attributes], @"bvlS");
    
    if ([style isEqualToString:@"OtrB"]) {
        return FMPSDBevelStyleOuter;
    }
    else if ([style isEqualToString:@"Embs"]) {
        return FMPSDBevelStyleEmboss;
    }
    else if ([style isEqualToString:@"PlEb"]) {
        return FMPSDBevelStylePillowEmboss;
    }
    else if ([style isEqualToString:@"strokeEmboss"]) {
        return FMPSDBevelStyleStrokeEmboss;
    }
    
    return FMPSDBevelStyleInner;
}

- (FMPSDBevelTechnique)bevelTechnique {
    
    NSString *technique = FMPSDBevelEnum([self attributes], @"bvlT");
    
    if ([technique isEqualToString:@"PrBL"]) {
        return FMPSDBevelTechniqueChiselHard;
    }
    else if ([technique isEqualToString:@"Slmt"]) {
        return FMPSDBevelTechniqueChiselSoft;
    }
    
    return FMPSDBevelTechniqueSmooth;
}

// The defaults are Photoshop's.
- (double)bevelDepth {
    return FMPSDBevelDouble([self attributes], @"srgR", 100.0);
}

- (BOOL)bevelDirectionUp {
    return ![FMPSDBevelEnum([self attributes], @"bvlD") isEqualToString:@"Out"];
}

- (double)bevelSize {
    return FMPSDBevelDouble([self attributes], @"blur", 5.0);
}

- (double)bevelSoften {
    return FMPSDBevelDouble([self attributes], @"Sftn", 0.0);
}

- (BOOL)bevelUsesGlobalLight {
    return [[[self attributes] objectForKey:@"uglg"] boolValue];
}

- (double)bevelAngle {
    
    if ([self bevelUsesGlobalLight] && [self psd]) {
        return [[self psd] globalLightAngle];
    }
    
    return FMPSDBevelDouble([self attributes], @"lagl", 120.0);
}

- (double)bevelAltitude {
    
    if ([self bevelUsesGlobalLight] && [self psd]) {
        return [[self psd] globalLightAltitude];
    }
    
    return FMPSDBevelDouble([self attributes], @"Lald", 30.0);
}

- (uint32_t)bevelHighlightBlendMode {
    
    NSString *modeString = [[self attributes] objectForKey:@"hglM"];
    
    return modeString ? FMPSDBlendModeFromDescriptorString(modeString) : 'scrn';
}

- (double)bevelHighlightOpacity {
    return FMPSDBevelDouble([self attributes], @"hglO", 75.0);
}

- (CGColorRef)bevelHighlightColor {
    return FMPSDBevelColor([self attributes], @"hglC", 1.0);
}

- (uint32_t)bevelShadowBlendMode {
    
    NSString *modeString = [[self attributes] objectForKey:@"sdwM"];
    
    return modeString ? FMPSDBlendModeFromDescriptorString(modeString) : 'mul ';
}

- (double)bevelShadowOpacity {
    return FMPSDBevelDouble([self attributes], @"sdwO", 75.0);
}

- (CGColorRef)bevelShadowColor {
    return FMPSDBevelColor([self attributes], @"sdwC", 0.0);
}

- (BOOL)bevelUsesContour {
    return [[[self attributes] objectForKey:@"useShape"] boolValue];
}

- (BOOL)bevelUsesTexture {
    return [[[self attributes] objectForKey:@"useTexture"] boolValue];
}

- (NSArray<NSDictionary *> *)bevelGlossContourPoints {
    return [self contourPointsForKey:@"TrnS"];
}

- (NSArray<NSDictionary *> *)bevelContourPoints {
    return [self contourPointsForKey:@"MpgS"];
}

- (double)bevelContourRange {
    return FMPSDBevelDouble([self attributes], @"Inpr", 50.0);
}

@end
