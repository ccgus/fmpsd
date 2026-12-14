//
//  FMPSDLayer.h
//  fmpsd
//
//  Created by August Mueller on 10/22/10.
//  Copyright 2010 Flying Meat Inc. All rights reserved.
//

#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <CoreImage/CoreImage.h>
#import "FMPSDStream.h"
#import "FMPSDDescriptor.h"
#import "FMPSDVectorShape.h"

@class FMPSD;

// Layers have at most 10 channels, but the composite image data can have up to 56 (alpha and spot channels).
#define FMPSDMaxChannels 56

@interface FMPSDLayer : NSObject {

    int32_t _maskTop;
    int32_t _maskLeft;
    int32_t _maskBottom;
    int32_t _maskRight;
    int32_t _maskWidth;
    int32_t _maskHeight;
    
    
    int32_t _maskTop2;
    int32_t _maskLeft2;
    int32_t _maskBottom2;
    int32_t _maskRight2;
    int32_t _maskWidth2;
    int32_t _maskHeight2;
    uint8_t  _maskColor;
    
    uint32_t _layerId;
    uint32_t _blendMode;
    
    CGImageRef _image;
    CGImageRef _mask;
    
    NSMutableArray *_tags;
    
    BOOL _isBase;
    
    int16_t _channelIds[FMPSDMaxChannels];
    uint64_t _channelLens[FMPSDMaxChannels];
    BOOL _printDebugInfo;
}

@property (assign) int32_t top;
@property (assign) int32_t left;
@property (assign) int32_t bottom;
@property (assign) int32_t right;
@property (assign) uint16_t channels;
@property (retain) NSString *layerName;
@property (weak) FMPSD *psd;
@property (retain) FMPSDDescriptor *textDescriptor;
@property (assign) CGAffineTransform textTransform; // The type layer's transform. tx and ty are the text's origin, in top-left coordinates.
@property (assign) BOOL isComposite;
@property (assign) int32_t width;
@property (assign) int32_t height;
@property (assign) BOOL isGroup;
@property (assign) BOOL isText;
@property (retain) NSMutableArray *layers;
@property (assign) uint32_t dividerType;
@property (weak) FMPSDLayer *parent;
@property (assign) BOOL visible;
@property (assign) BOOL transparencyProtected;
@property (assign) uint8_t opacity;
@property (assign) BOOL printDebugInfo;
@property (assign) uint32_t blendMode;
@property (retain) NSDictionary *textProperties;
@property CGImageRef image;
@property (retain) FMPSDDescriptor *layerEffects;

// Fill opacity ('iOpa'), 0–255. This fades the layer's content but not its effects. Defaults to 255.
@property (assign) uint8_t fillOpacity;

// The vector mask, fill, stroke, and live shape info for shape layers. This can also be set for a regular layer that
// only has a vector mask, or a fill layer without one, so check -isShape.
@property (retain) FMPSDVectorShape *vectorShape;

// YES if this layer is a Photoshop shape layer: a fill layer with a vector mask.
- (BOOL)isShape;

// The layer's master "Effects" visibility switch (masterFXSwitch). When this is NO, Photoshop hides all of the
// layer's effects, even ones whose own enab flag is YES. Defaults to YES when the file doesn't specify it.
- (BOOL)layerEffectsEnabled;

- (BOOL)hasDropShadow;
- (FMPSDDescriptor *)dropShadow;

- (void)setDropShadowEnabled:(BOOL)enabled color:(CGColorRef)color opacity:(double)opacity angle:(double)angle distance:(double)distance size:(double)size;

// Inner Shadow uses an IrSh descriptor. Opacity is a percentage (0–100).
- (BOOL)hasInnerShadow;
- (FMPSDDescriptor *)innerShadow;
- (void)setInnerShadowEnabled:(BOOL)enabled color:(CGColorRef)color opacity:(double)opacity angle:(double)angle distance:(double)distance size:(double)size;

// Color Overlay uses an SoFi descriptor. Opacity is a percentage (0–100).
- (BOOL)hasColorOverlay;
- (FMPSDDescriptor *)colorOverlay;
- (void)setColorOverlayEnabled:(BOOL)enabled color:(CGColorRef)color opacity:(double)opacity;
// blendMode uses the same four-character codes as the layer's blendMode property.
- (void)setColorOverlayEnabled:(BOOL)enabled color:(CGColorRef)color opacity:(double)opacity blendMode:(uint32_t)blendMode;

// Gradient Overlay uses a GrFl descriptor. See FMPSDDescriptor+GradientOverlay.h for reading it.
- (BOOL)hasGradientOverlay;
- (FMPSDDescriptor *)gradientOverlay;

// Stroke uses an FrFX descriptor. See FMPSDDescriptor+Stroke.h for reading it.
- (BOOL)hasStroke;
- (FMPSDDescriptor *)stroke;

// Outer Glow uses an OrGl descriptor. See FMPSDDescriptor+OuterGlow.h for reading it.
- (BOOL)hasOuterGlow;
- (FMPSDDescriptor *)outerGlow;

// Inner Glow uses an IrGl descriptor. See FMPSDDescriptor+InnerGlow.h for reading it.
- (BOOL)hasInnerGlow;
- (FMPSDDescriptor *)innerGlow;

// Satin uses a ChFX descriptor. See FMPSDDescriptor+Satin.h for reading it.
- (BOOL)hasSatin;
- (FMPSDDescriptor *)satin;

// Bevel and Emboss uses an ebbl descriptor. See FMPSDDescriptor+Bevel.h for reading it.
- (BOOL)hasBevel;
- (FMPSDDescriptor *)bevel;

// Pattern Overlay uses a patternFill descriptor. See FMPSDDescriptor+PatternOverlay.h for reading it.
- (FMPSDDescriptor *)patternOverlay;

// Photoshop can put more than one Drop Shadow, Inner Shadow, Color Overlay, Gradient Overlay, or Stroke on a layer.
// A layer that uses that stores its effects in an 'lmfx' block instead of 'lfx2', with each kind as a list (like
// 'dropShadowMulti'). These return every effect of that kind on the layer, single or listed, in Photoshop's order (the
// top one first). Photoshop's disabled placeholders (present = NO) are left out, but effects that are just turned off
// are included. The single effect methods above only look at the single effect.
- (NSArray<FMPSDDescriptor *> *)layerEffectsWithKey:(NSString *)singleKey multiKey:(NSString *)multiKey;
- (NSArray<FMPSDDescriptor *> *)dropShadows;
- (NSArray<FMPSDDescriptor *> *)innerShadows;
- (NSArray<FMPSDDescriptor *> *)colorOverlays;
- (NSArray<FMPSDDescriptor *> *)gradientOverlays;
- (NSArray<FMPSDDescriptor *> *)strokes;

+ (instancetype)layerWithStream:(FMPSDStream*)stream psd:(FMPSD*)psd error:(NSError *__autoreleasing *)err;
+ (instancetype)layerWithSize:(CGSize)s psd:(FMPSD*)psd;
+ (instancetype)baseLayer;

- (BOOL)readCompositeImageDataFromStream:(FMPSDStream *)stream encoding:(uint16_t)encoding error:(NSError *__autoreleasing *)err;
- (BOOL)readImageDataFromStream:(FMPSDStream*)stream lineLengths:(uint32_t *)lineLengths needReadPlanInfo:(BOOL)needsPlaneInfo error:(NSError *__autoreleasing *)err;
- (void)writeLayerInfoToStream:(FMPSDStream*)stream;
- (void)writeImageDataToStream:(FMPSDStream*)stream;

- (CGRect)frame;
- (void)setFrame:(CGRect)frame;
- (void)setMaskFrame:(CGRect)frame;
- (CGRect)maskFrame;
- (CGImageRef)mask;
- (void)setMask:(CGImageRef)value;
- (uint8_t)maskColor;

- (CIImage*)CIImageForComposite;

- (void)addLayerToGroup:(FMPSDLayer*)layer;
- (void)printTree:(NSString*)spacing;

- (NSInteger)countOfSubLayers;

- (void)setupChannelIdsForCompositeRead;


@end
