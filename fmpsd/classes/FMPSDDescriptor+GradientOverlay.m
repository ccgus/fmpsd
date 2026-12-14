//
//  FMPSDDescriptor+GradientOverlay.m
//  fmpsd
//
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import "FMPSDDescriptor+GradientOverlay.h"
#import "FMPSD.h"
#import "FMPSDGradient.h"

// This lives in FMPSDGradient.m.
@interface FMPSDGradient (FMPSDGradientOverlayPrivate)
- (void)loadDescriptor:(FMPSDDescriptor*)grad;
@end

static double FMPSDGradientOverlayDouble(NSDictionary *atts, NSString *key, double defaultValue) {

    id v = [atts objectForKey:key];

    if ([v isKindOfClass:[NSNumber class]]) {
        return [v doubleValue];
    }

    return defaultValue;
}

@implementation FMPSDDescriptor (GradientOverlay)

- (BOOL)gradientOverlayEnabled {
    return [[[self attributes] objectForKey:@"enab"] boolValue];
}

- (uint32_t)gradientOverlayBlendMode {
    NSString *modeString = [[self attributes] objectForKey:@"Md  "];
    return FMPSDBlendModeFromDescriptorString(modeString);
}

- (double)gradientOverlayOpacity {
    return FMPSDGradientOverlayDouble([self attributes], @"Opct", 100.0);
}

- (FMPSDGradient *)gradientOverlayGradient {

    FMPSDDescriptor *grad = [[self attributes] objectForKey:@"Grad"];
    if (![grad isKindOfClass:[FMPSDDescriptor class]]) {
        return nil;
    }

    FMPSDGradient *gradient = [FMPSDGradient new];
    [gradient loadDescriptor:grad];

    return gradient;
}

- (FMPSDGradientOverlayStyle)gradientOverlayStyle {

    NSString *type = [[[self attributes] objectForKey:@"Type"] description];
    type = [type stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];

    if ([type isEqualToString:@"Rdl"]) {
        return FMPSDGradientOverlayStyleRadial;
    }
    else if ([type isEqualToString:@"Angl"]) {
        return FMPSDGradientOverlayStyleAngle;
    }
    else if ([type isEqualToString:@"Rflc"]) {
        return FMPSDGradientOverlayStyleReflected;
    }
    else if ([type isEqualToString:@"Dmnd"]) {
        return FMPSDGradientOverlayStyleDiamond;
    }
    else if ([type isEqualToString:@"shapeburst"]) {
        return FMPSDGradientOverlayStyleShapeBurst;
    }

    return FMPSDGradientOverlayStyleLinear;
}

- (double)gradientOverlayAngle {
    return FMPSDGradientOverlayDouble([self attributes], @"Angl", 0.0); // Photoshop leaves Angl out when it's 0.
}

- (double)gradientOverlayScale {
    return FMPSDGradientOverlayDouble([self attributes], @"Scl ", 100.0) / 100.0;
}

- (BOOL)gradientOverlayReversed {
    return [[[self attributes] objectForKey:@"Rvrs"] boolValue];
}

- (BOOL)gradientOverlayAlignedWithLayer {

    id align = [[self attributes] objectForKey:@"Algn"];
    if (!align) {
        return YES;
    }

    return [align boolValue];
}

- (CGPoint)gradientOverlayOffset {

    FMPSDDescriptor *offset = [[self attributes] objectForKey:@"Ofst"];
    if (![offset isKindOfClass:[FMPSDDescriptor class]]) {
        return CGPointZero;
    }

    // Percentages, and Photoshop's vertical goes down.
    CGFloat x = FMPSDGradientOverlayDouble([offset attributes], @"Hrzn", 0.0) / 100.0;
    CGFloat y = FMPSDGradientOverlayDouble([offset attributes], @"Vrtc", 0.0) / 100.0;

    return CGPointMake(x, -y);
}

@end
