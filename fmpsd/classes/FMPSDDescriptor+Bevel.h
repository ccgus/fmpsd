//
//  FMPSDDescriptor+Bevel.h
//  fmpsd
//
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import <CoreGraphics/CoreGraphics.h>
#import "FMPSDDescriptor.h"

typedef NS_ENUM(NSInteger, FMPSDBevelStyle) {
    FMPSDBevelStyleInner = 0,       // 'InrB'
    FMPSDBevelStyleOuter,           // 'OtrB'
    FMPSDBevelStyleEmboss,          // 'Embs'
    FMPSDBevelStylePillowEmboss,    // 'PlEb'
    FMPSDBevelStyleStrokeEmboss,    // 'strokeEmboss'
};

typedef NS_ENUM(NSInteger, FMPSDBevelTechnique) {
    FMPSDBevelTechniqueSmooth = 0,  // 'SfBL'
    FMPSDBevelTechniqueChiselHard,  // 'PrBL'
    FMPSDBevelTechniqueChiselSoft,  // 'Slmt'
};

// Call these methods on the ebbl descriptor returned by FMPSDLayer's -bevel.
@interface FMPSDDescriptor (Bevel)

@property (nonatomic, readonly) BOOL bevelEnabled;

// Photoshop writes a disabled placeholder Bevel and Emboss on layers that have never used one, with "present" set to NO.
// This is NO for those, and YES for a bevel that's been added to the layer (even if it's turned off).
@property (nonatomic, readonly) BOOL bevelPresent;

@property (nonatomic, readonly) FMPSDBevelStyle bevelStyle;
@property (nonatomic, readonly) FMPSDBevelTechnique bevelTechnique;
@property (nonatomic, readonly) double bevelDepth;        // Percentage (1–1000).
@property (nonatomic, readonly) BOOL bevelDirectionUp;    // NO for 'Out ' (Down).
@property (nonatomic, readonly) double bevelSize;         // Pixels.
@property (nonatomic, readonly) double bevelSoften;       // Pixels.

// When the bevel uses the document's global light, these come from the document.
@property (nonatomic, readonly) BOOL bevelUsesGlobalLight;
@property (nonatomic, readonly) double bevelAngle;        // Degrees.
@property (nonatomic, readonly) double bevelAltitude;     // Degrees.

@property (nonatomic, readonly) uint32_t bevelHighlightBlendMode;
@property (nonatomic, readonly) double bevelHighlightOpacity;  // Percentage (0–100).
@property (nonatomic, readonly) CGColorRef bevelHighlightColor; // Converted to sRGB.

@property (nonatomic, readonly) uint32_t bevelShadowBlendMode;
@property (nonatomic, readonly) double bevelShadowOpacity;     // Percentage (0–100).
@property (nonatomic, readonly) CGColorRef bevelShadowColor;    // Converted to sRGB.

// How the light falls off: the lighting is put through this contour. See -[FMPSDDescriptor contourPointsForKey:] for
// the points. A straight line when there's none.
@property (nonatomic, readonly) NSArray<NSDictionary *> *bevelGlossContourPoints;

// The Contour option, which changes the shape of the bevel's slope, over bevelContourRange of it.
@property (nonatomic, readonly) BOOL bevelUsesContour;
@property (nonatomic, readonly) NSArray<NSDictionary *> *bevelContourPoints;
@property (nonatomic, readonly) double bevelContourRange;  // Percentage (0–100).

// The Texture option.
@property (nonatomic, readonly) BOOL bevelUsesTexture;

@end
