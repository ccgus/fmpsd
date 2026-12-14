//
//  FMPSD.h
//  fmpsd
//
//  Created by August Mueller on 11/6/09.
//  Copyright 2009 Flying Meat Inc. All rights reserved.
//

#define NS_BUILD_32_LIKE_64 1

#import <Foundation/Foundation.h>
#import <CoreImage/CoreImage.h>
#import <Accelerate/Accelerate.h>
#import "FMPSDLayer.h"
#import "FMPSDUtils.h"
#import "FMPSDPattern.h"

#ifdef DEBUG
#ifndef debug
    #define debug(...) NSLog(__VA_ARGS__)
#endif
#ifndef FMAssert
    #define FMAssert assert
#endif
#else
    #define debug(...)
    #define FMAssert(...)
#endif

#define FMUnused(x) (void)x
    // For tagging unused variable (in release version) to avoid warning


#define TSDebug(...) { if (TSDebugOn) { NSLog(__VA_ARGS__); } }

typedef enum {
    FMPSDBitmapMode = 0,
    FMPSDGrayscaleMode = 1,
    FMPSDIndexedMode = 2,
    FMPSDRGBMode = 3,
    FMPSDCMYKMode = 4,
    FMPSDMultichannelMode = 7,
    FMPSDDuotoneMode = 8,
    FMPSDLabMode = 9
} FMPSDMode;


typedef enum {
    FMPSDLayerTypeNormal,
    FMPSDLayerTypeFolder,
    FMPSDLayerTypeHidden
} FMPSDLayerType;


extern BOOL FMPSDPrintDebugInfo;

// A ruler guide, from the grid and guides information resource (1032).
@interface FMPSDGuide : NSObject

// In pixels, measured from the left edge of the document for vertical guides, and from the top edge for horizontal
// guides. Photoshop stores guide locations in 1/32 pixel increments, so this can be fractional.
@property (assign) CGFloat location;
@property (assign) BOOL isVertical;

@end

@interface FMPSD : NSObject {
    
    uint16_t _version;
    uint16_t _channels;
    
    uint32_t _width;
    uint32_t _height;
    
    uint16_t _depth;
    uint16_t _colorMode;
    
    FMPSDLayer *_baseLayerGroup;
    NSMutableArray *_resourceTags;
    
    NSData *_colormapData;
    NSData *_iccProfile;
    NSData *_slices;
    
    FMPSDLayer *_compositeLayer;
    
    BOOL _printDebugInfo;
    
    CGImageRef _savingCompositeImageRef;
    
    CGColorSpaceRef _colorSpace;
    CGColorSpaceRef _sourceCMYKColorSpace;
    CGColorSpaceRef _sourceGrayscaleColorSpace;

    NSArray<NSString*> *_alphaChannelNames;
}


@property (assign) uint32_t width;
@property (assign) uint32_t height;
@property (assign) uint16_t depth;
@property (assign) uint16_t colorMode;
@property (assign) float dpi;
@property (retain) FMPSDLayer *compositeLayer;
@property (retain) FMPSDLayer *baseLayerGroup;
@property (assign) BOOL compressLayerData;
@property (assign) int32_t globalLightAngle;
@property (assign) int32_t globalLightAltitude; // Degrees. 30, Photoshop's default, when the file doesn't have one.

// The patterns layer effects use, from the document's 'Patt', 'Pat2' and 'Pat3' blocks.
@property (strong) NSArray<FMPSDPattern *> *patterns;

// The pattern with the identifier, or if there isn't one, the first one with the name. Either can be nil.
- (FMPSDPattern *)patternWithIdentifier:(NSString *)identifier name:(NSString *)name;
@property (retain) NSArray<FMPSDGuide*> *guides;

// Alpha and spot channels in the composite image data past the color channels and transparency, in file order. Each
// one is a document sized layer with a grayscale image, named after its channel when the file has the names. These
// are only read in, they aren't written out.
@property (retain) NSArray<FMPSDLayer*> *extraChannels;

+ (instancetype)imageWithContentsOfURL:(NSURL*)fileURL error:(NSError *__autoreleasing *)err;
+ (instancetype)imageWithContentsOfURL:(NSURL*)fileURL error:(NSError *__autoreleasing *)err printDebugInfo:(BOOL)debugInfo;
+ (void)printDebugInfoForFileAtURL:(NSURL*)fileURL;

- (uint16_t)version;
- (uint16_t)channels;

// PSB files (version 2, Photoshop's Large Document Format) store some lengths in 8 bytes instead of 4.
- (BOOL)isLargeDocument;
// A section or channel data length: 8 bytes in a PSB file, 4 in a PSD.
- (uint64_t)readLengthFromStream:(FMPSDStream*)stream;
// A tagged block's length. In a PSB file, blocks with an '8B64' signature and a handful of keys ('Lr16', 'LMsk', etc)
// have 8 byte lengths.
- (uint64_t)readLengthFromStream:(FMPSDStream*)stream taggedBlockSignature:(uint32_t)signature key:(uint32_t)key;
// The byte count of an RLE compressed row: 4 bytes in a PSB file, 2 in a PSD.
- (uint32_t)readRowLengthFromStream:(FMPSDStream*)stream;
- (size_t)rowLengthSize;

// RGB colors in a 32 bit document's descriptors (shape fills, strokes, gradients, layer effects) are linear, like its
// pixels. This turns a 0..1 component into an sRGB encoded one for 32 bit documents, and returns it as is otherwise.
- (CGFloat)encodedColorComponent:(CGFloat)component;

- (NSData*)PSDData;
- (void)writeToFile:(NSURL*)fileURL;
- (CIImage*)compositeCIImage;

- (void)setSavingCompositeImageRef:(CGImageRef)img;

// The color space the channel data was in on disk, when reading a CMYK mode file. Layer images are converted to RGB.
- (CGColorSpaceRef)sourceCMYKColorSpace;
// Grayscale source profile, used when converting 8-bit gray channel data to RGB.
- (CGColorSpaceRef)sourceGrayscaleColorSpace;

@property CGColorSpaceRef colorSpace;

@end

#define FMPSDCheckSig(psd_sig_lookfor__, psd__sig__, psd__stream__, err__) { \
psd__sig__ = [psd__stream__ readInt32];\
if (!((psd__sig__ == psd_sig_lookfor__))) { \
NSString *s = [NSString stringWithFormat:@"%s:%d invalid signature at loc %ld '%@', expected '%@'", __FUNCTION__, __LINE__, [psd__stream__ location],  FMPSDStringForHFSTypeCode(psd__sig__), FMPSDStringForHFSTypeCode(psd_sig_lookfor__)];\
NSLog(@"%@", s);\
if (err) { *err__ = [NSError errorWithDomain:@"8BIM" code:1 userInfo:[NSDictionary dictionaryWithObject:s forKey:NSLocalizedDescriptionKey]]; }\
return NO;\
}}\

#define FMPSDCheck8BIMSig(psd__sig__, psd__stream__, err__) { \
psd__sig__ = [psd__stream__ readInt32];\
if (!((psd__sig__ == '8BIM') || (psd__sig__ == '8B64') || (psd__sig__ == 'MeSa'))) { \
NSString *s = [NSString stringWithFormat:@"%s:%d invalid signature at loc %ld %@", __FUNCTION__, __LINE__, [psd__stream__ location],  FMPSDStringForHFSTypeCode(psd__sig__)];\
NSLog(@"%@", s);\
if (err) { *err__ = [NSError errorWithDomain:@"8BIM" code:1 userInfo:[NSDictionary dictionaryWithObject:s forKey:NSLocalizedDescriptionKey]]; }\
return NO;\
}}\

void FMPSDDebug(NSString *format, ...);

