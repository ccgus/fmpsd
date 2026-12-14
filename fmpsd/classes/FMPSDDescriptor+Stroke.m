//
//  FMPSDDescriptor+Stroke.m
//  fmpsd
//
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import "FMPSDDescriptor+Stroke.h"
#import "FMPSD.h"
#import "FMPSDGradient.h"
#import "FMPSDDescriptor+PatternOverlay.h"

// This lives in FMPSDGradient.m.
@interface FMPSDGradient (FMPSDStrokePrivate)
- (void)loadDescriptor:(FMPSDDescriptor*)grad;
@end

static double FMPSDStrokeDouble(NSDictionary *atts, NSString *key, double defaultValue) {

    id v = [atts objectForKey:key];

    if ([v isKindOfClass:[NSNumber class]]) {
        return [v doubleValue];
    }

    return defaultValue;
}

static NSString *FMPSDStrokeEnumString(NSDictionary *atts, NSString *key) {

    id v = [atts objectForKey:key];

    if (!v) {
        return nil;
    }

    return [[v description] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
}

@implementation FMPSDDescriptor (Stroke)

- (BOOL)strokeEnabled {
    return [[[self attributes] objectForKey:@"enab"] boolValue];
}

- (uint32_t)strokeBlendMode {
    NSString *modeString = [[self attributes] objectForKey:@"Md  "];
    return FMPSDBlendModeFromDescriptorString(modeString);
}

- (double)strokeOpacity {
    return FMPSDStrokeDouble([self attributes], @"Opct", 100.0);
}

- (double)strokeSize {
    return FMPSDStrokeDouble([self attributes], @"Sz  ", 3.0); // Photoshop's default size.
}

- (FMPSDStrokePosition)strokePosition {

    NSString *position = FMPSDStrokeEnumString([self attributes], @"Styl");

    if ([position isEqualToString:@"InsF"]) {
        return FMPSDStrokePositionInside;
    }
    else if ([position isEqualToString:@"CtrF"]) {
        return FMPSDStrokePositionCenter;
    }

    return FMPSDStrokePositionOutside;
}

- (FMPSDStrokeFillType)strokeFillType {

    NSString *type = FMPSDStrokeEnumString([self attributes], @"PntT");

    if ([type isEqualToString:@"GrFl"]) {
        return FMPSDStrokeFillTypeGradient;
    }
    else if ([type isEqualToString:@"Ptrn"]) {
        return FMPSDStrokeFillTypePattern;
    }

    return FMPSDStrokeFillTypeColor;
}

- (CGColorRef)strokeColor {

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

- (FMPSDGradient *)strokeGradient {

    FMPSDDescriptor *grad = [[self attributes] objectForKey:@"Grad"];
    if (![grad isKindOfClass:[FMPSDDescriptor class]]) {
        return nil;
    }

    FMPSDGradient *gradient = [FMPSDGradient new];
    [gradient loadDescriptor:grad];

    return gradient;
}

// A gradient stroke stores its settings with the same keys as a Gradient Overlay.
- (FMPSDGradientOverlayStyle)strokeGradientStyle {
    return [self gradientOverlayStyle];
}

- (double)strokeGradientAngle {
    return [self gradientOverlayAngle];
}

- (double)strokeGradientScale {
    return [self gradientOverlayScale];
}

- (BOOL)strokeGradientReversed {
    return [self gradientOverlayReversed];
}

- (BOOL)strokeGradientAlignedWithLayer {
    return [self gradientOverlayAlignedWithLayer];
}

- (CGPoint)strokeGradientOffset {
    return [self gradientOverlayOffset];
}

// A pattern stroke stores its pattern with the same keys as a Pattern Overlay.
- (FMPSDPattern *)strokePattern {
    return [self patternOverlayPattern];
}

- (NSString *)strokePatternName {
    return [self patternOverlayPatternName];
}

- (double)strokePatternScale {
    return [self patternOverlayScale];
}

- (CGPoint)strokePatternPhase {
    return [self patternOverlayPhase];
}

@end
