//
//  FMPSDDescriptor+PatternOverlay.m
//  fmpsd
//
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import "FMPSDDescriptor+PatternOverlay.h"
#import "FMPSD.h"
#import "FMPSDPattern.h"

static double FMPSDPatternOverlayDouble(NSDictionary *atts, NSString *key, double defaultValue) {
    
    id v = [atts objectForKey:key];
    
    if ([v isKindOfClass:[NSNumber class]]) {
        return [v doubleValue];
    }
    
    return defaultValue;
}

@implementation FMPSDDescriptor (PatternOverlay)

- (BOOL)patternOverlayEnabled {
    return [[[self attributes] objectForKey:@"enab"] boolValue];
}

- (BOOL)patternOverlayPresent {
    
    NSNumber *present = [[self attributes] objectForKey:@"present"];
    
    // Older files don't have the key, and only store the effects that were used.
    if (!present) {
        return YES;
    }
    
    return [present boolValue];
}

- (uint32_t)patternOverlayBlendMode {
    
    NSString *modeString = [[self attributes] objectForKey:@"Md  "];
    
    return modeString ? FMPSDBlendModeFromDescriptorString(modeString) : 'norm';
}

// The defaults are Photoshop's.
- (double)patternOverlayOpacity {
    return FMPSDPatternOverlayDouble([self attributes], @"Opct", 100.0);
}

- (double)patternOverlayScale {
    return FMPSDPatternOverlayDouble([self attributes], @"Scl ", 100.0);
}

- (BOOL)patternOverlayLinkedWithLayer {
    
    NSNumber *linked = [[self attributes] objectForKey:@"Algn"];
    
    return linked ? [linked boolValue] : YES;
}

- (CGPoint)patternOverlayPhase {
    
    FMPSDDescriptor *phase = [[self attributes] objectForKey:@"phase"];
    
    if (![phase isKindOfClass:[FMPSDDescriptor class]]) {
        return CGPointZero;
    }
    
    return CGPointMake(FMPSDPatternOverlayDouble([phase attributes], @"Hrzn", 0), FMPSDPatternOverlayDouble([phase attributes], @"Vrtc", 0));
}

- (FMPSDDescriptor *)patternOverlayPatternDescriptor {
    
    FMPSDDescriptor *pattern = [[self attributes] objectForKey:@"Ptrn"];
    
    return [pattern isKindOfClass:[FMPSDDescriptor class]] ? pattern : nil;
}

- (NSString *)patternOverlayPatternName {
    
    id name = [[[self patternOverlayPatternDescriptor] attributes] objectForKey:@"Nm  "];
    
    return [name isKindOfClass:[NSString class]] ? [name stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"\0"]] : nil;
}

- (NSString *)patternOverlayPatternIdentifier {
    
    id identifier = [[[self patternOverlayPatternDescriptor] attributes] objectForKey:@"Idnt"];
    
    return [identifier isKindOfClass:[NSString class]] ? [identifier stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"\0"]] : nil;
}

- (FMPSDPattern *)patternOverlayPattern {
    return [[self psd] patternWithIdentifier:[self patternOverlayPatternIdentifier] name:[self patternOverlayPatternName]];
}

@end
