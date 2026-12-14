//
//  FMPSD.m
//  fmpsd
//
//  Created by August Mueller on 11/6/09.
//  Copyright 2009 Flying Meat Inc. All rights reserved.
//


#import "FMPSD.h"
#import "FMPSDStream.h"
#import "FMPSDUtils.h"
#import <ImageIO/ImageIO.h>
#import <QuartzCore/QuartzCore.h>

BOOL FMPSDPrintDebugInfo = NO;

@interface NSData (private)
- (id)initWithBase64Encoding:(NSString*)s;
@end

@interface FMPSD ()
- (BOOL)readDataAtURL:(NSURL*)url error:(NSError *__autoreleasing *)err;
@end


@implementation FMPSDGuide

- (NSString*)description {
    return [NSString stringWithFormat:@"%@ %@ %f", [super description], _isVertical ? @"vertical" : @"horizontal", _location];
}

@end


@implementation FMPSD

@synthesize baseLayerGroup=_baseLayerGroup;
@synthesize width=_width;
@synthesize height=_height;
@synthesize depth=_depth;
@synthesize colorMode=_colorMode;
@synthesize compositeLayer=_compositeLayer;

+ (instancetype)imageWithContentsOfURL:(NSURL*)fileURL error:(NSError *__autoreleasing *)err printDebugInfo:(BOOL)debugInfo {
    
    if (![[[NSFileManager alloc] init] fileExistsAtPath:[fileURL path]]) {
        return nil;
    }
    
    FMPSD *psd = [[self alloc] init];
    
    // defaults write com.flyingmeat.Acorn4 FMPSDDebug 1
    FMPSDPrintDebugInfo = debugInfo || [[NSUserDefaults standardUserDefaults] boolForKey:@"FMPSDDebug"];
    
    @try {
        
        if (![psd readDataAtURL:fileURL error:err]) {
            debug(@"Failure reading %@", fileURL);
            debug(@"%s:%d Not a valid PSD, returning nil.", __FUNCTION__, __LINE__);
            return nil;
        }
    }
    @catch (NSException *exception) {
        NSLog(@"%@", exception);
        return nil;
    }
    
    
    return psd;
    
}

+ (instancetype)imageWithContentsOfURL:(NSURL*)fileURL error:(NSError *__autoreleasing *)err {
    return [self imageWithContentsOfURL:fileURL error:err printDebugInfo:NO];
}


- (id)init {
	self = [super init];
    
    if (self != nil) {
        FMPSDPrintDebugInfo = FMPSDPrintDebugInfo || [[NSUserDefaults standardUserDefaults] boolForKey:@"FMPSDDebug"];
        [self setBaseLayerGroup:[FMPSDLayer baseLayer]];
        _compressLayerData = YES;
        _dpi = 72.0;
        _globalLightAltitude = 30;
	}
    
	return self;
}

- (void)dealloc {
    
    _baseLayerGroup = nil;
    
    _resourceTags = nil;
    
    _compositeLayer = nil;
    
    _iccProfile = nil;
    
    if (_savingCompositeImageRef) {
        CGImageRelease(_savingCompositeImageRef);
        _savingCompositeImageRef = nil;
    }
    
    if (_colorSpace) {
        CGColorSpaceRelease(_colorSpace);
        _colorSpace = nil;
    }

    if (_sourceCMYKColorSpace) {
        CGColorSpaceRelease(_sourceCMYKColorSpace);
        _sourceCMYKColorSpace = nil;
    }

    if (_sourceGrayscaleColorSpace) {
        CGColorSpaceRelease(_sourceGrayscaleColorSpace);
        _sourceGrayscaleColorSpace = nil;
    }

}

- (NSData*)resoultionData {
    
#define FMPSD_WRITE_RESOLUTION_INFO 1
#ifdef FMPSD_WRITE_RESOLUTION_INFO
    FMPSDStream *writeStream = [FMPSDStream PSDStreamForWritingToMemory];

    int32_t  horResolutionInt   = _dpi * 65536.0;
    uint16_t horResolutionUnit  = 1; // 1 is ppinch, 2 is ppcentimeter
    uint16_t widthUnit          = 1; // 1 in, 2 cm, 3 pt, 4 picas, 5 columns
    int32_t  vertResolutionInt  = _dpi * 65536.0;
    uint16_t vertResolutionUnit = 1;
    uint16_t heightUnit         = 1;
    
    [writeStream writeSInt32:horResolutionInt];
    [writeStream writeInt16:horResolutionUnit];
    [writeStream writeInt16:widthUnit];
    
    [writeStream writeSInt32:vertResolutionInt];
    [writeStream writeInt16:vertResolutionUnit];
    [writeStream writeInt16:heightUnit];
    
    FMAssert([writeStream location] == 16);
    
    return [writeStream outputData];
    
#else
    // we're always 72 right now.
    
    unsigned char resInfo[] = {
        0x00, 0x48, 0x00, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x48, 0x00, 0x00, 0x00, 0x01, 0x00, 0x01
    };
    
    FMAssert(sizeof(resInfo) == 16);
    
    return [NSData dataWithBytes:resInfo length:sizeof(resInfo)];
#endif
}

- (NSData*)iccProfile {
    
    if (_colorSpace) {
        
        NSData *d = (__bridge_transfer NSData*)CGColorSpaceCopyICCData(_colorSpace);
        
        if (d) {
            return d;
        }
        
        debug(@"crap, no icc profile for %@", _colorSpace);
    }
    
    unsigned char c[] = {
        0x0, 0x0, 0x2, 0x28, 0x41, 0x44, 0x42, 0x45, 0x2, 0x10, 0x0, 0x0, 0x6D, 0x6E, 0x74, 0x72, 0x52, 0x47, 0x42, 0x20, 0x58, 0x59, 0x5A, 0x20, 0x7, 0xCF, 0x0, 0x6, 0x0, 0x3, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x61, 0x63, 0x73, 0x70, 0x41, 0x50, 0x50, 0x4C, 0x0, 0x0, 0x0, 0x0, 0x6E, 0x6F, 0x6E, 0x65, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x1, 0x0, 0x0, 0xF6, 0xD6, 0x0, 0x1, 0x0, 0x0, 0x0, 0x0, 0xD3, 0x2D, 0x41, 0x44, 0x42, 0x45, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0A, 0x63, 0x70, 0x72, 0x74, 0x0, 0x0, 0x0, 0xFC, 0x0, 0x0, 0x0, 0x32, 0x64, 0x65, 0x73, 0x63, 0x0, 0x0, 0x1, 0x30, 0x0, 0x0, 0x0, 0x64, 0x77, 0x74, 0x70, 0x74, 0x0, 0x0, 0x1, 0x94, 0x0, 0x0, 0x0, 0x14, 0x62, 0x6B, 0x70, 0x74, 0x0, 0x0, 0x1, 0xA8, 0x0, 0x0, 0x0, 0x14, 0x72, 0x54, 0x52, 0x43, 0x0, 0x0, 0x1, 0xBC, 0x0, 0x0, 0x0, 0x0E, 0x67, 0x54, 0x52, 0x43, 0x0, 0x0, 0x1, 0xCC, 0x0, 0x0, 0x0, 0x0E, 0x62, 0x54, 0x52, 0x43, 0x0, 0x0, 0x1, 0xDC, 0x0, 0x0, 0x0, 0x0E, 0x72, 0x58, 0x59, 0x5A, 0x0, 0x0, 0x1, 0xEC, 0x0, 0x0, 0x0, 0x14, 0x67, 0x58, 0x59, 0x5A, 0x0, 0x0, 0x2, 0x0, 0x0, 0x0, 0x0, 0x14, 0x62, 0x58, 0x59, 0x5A, 0x0, 0x0, 0x2, 0x14, 0x0, 0x0, 0x0, 0x14, 0x74, 0x65, 0x78, 0x74, 0x0, 0x0, 0x0, 0x0, 0x43, 0x6F, 0x70, 0x79, 0x72, 0x69, 0x67, 0x68, 0x74, 0x20, 0x31, 0x39, 0x39, 0x39, 0x20, 0x41, 0x64, 0x6F, 0x62, 0x65, 0x20, 0x53, 0x79, 0x73, 0x74, 0x65, 0x6D, 0x73, 0x20, 0x49, 0x6E, 0x63, 0x6F, 0x72, 0x70, 0x6F, 0x72, 0x61, 0x74, 0x65, 0x64, 0x0, 0x0, 0x0, 0x64, 0x65, 0x73, 0x63, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0A, 0x41, 0x70, 0x70, 0x6C, 0x65, 0x20, 0x52, 0x47, 0x42, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x58, 0x59, 0x5A, 0x20, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0xF3, 0x51, 0x0, 0x1, 0x0, 0x0, 0x0, 0x1, 0x16, 0xCC, 0x58, 0x59, 0x5A, 0x20, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x63, 0x75, 0x72, 0x76, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x1, 0x1, 0xCD, 0x0, 0x0, 0x63, 0x75, 0x72, 0x76, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x1, 0x1, 0xCD, 0x0, 0x0, 0x63, 0x75, 0x72, 0x76, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x1, 0x1, 0xCD, 0x0, 0x0, 0x58, 0x59, 0x5A, 0x20, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x79, 0xBD, 0x0, 0x0, 0x41, 0x52, 0x0, 0x0, 0x4, 0xB9, 0x58, 0x59, 0x5A, 0x20, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x56, 0xF8, 0x0, 0x0, 0xAC, 0x2F, 0x0, 0x0, 0x1D, 0x3, 0x58, 0x59, 0x5A, 0x20, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x26, 0x22, 0x0, 0x0, 0x12, 0x7F, 0x0, 0x0, 0xB1, 0x70
    };
    
    FMAssert(sizeof(c) == 552);
    
    return [NSData dataWithBytes:c length:sizeof(c)];
}


- (NSData*)exifData {
    
    NSString *s = @"TU0AKgAAAAgAAYdpAAQAAAABAAAAGgAAAAAAAqACAAQAAAABAAAAZKADAAQAAAABAAAAZAAAAAA=";
    
    NSData *data = [[NSData alloc] initWithBase64Encoding:s];
    
    return data;
}

- (FMPSDPattern *)patternWithIdentifier:(NSString *)identifier name:(NSString *)name {
    
    for (FMPSDPattern *pattern in _patterns) {
        if (identifier && [[pattern identifier] isEqualToString:identifier]) {
            return pattern;
        }
    }
    
    for (FMPSDPattern *pattern in _patterns) {
        if (name && [[pattern name] isEqualToString:name]) {
            return pattern;
        }
    }
    
    return nil;
}

- (CGColorSpaceRef)colorSpace {
    
    if (!_colorSpace) {
        _colorSpace = CGColorSpaceCreateWithName(kCGColorSpaceGenericRGB);
    }
    
    return _colorSpace;
}

- (void)setColorSpace:(CGColorSpaceRef)colorSpace {
	
    if (_colorSpace) {
        CGColorSpaceRelease(_colorSpace);
        _colorSpace = nil;
    }
	
    if (colorSpace) {
        _colorSpace = CGColorSpaceRetain(colorSpace);
    }
}

- (void)loadColorSpaceFromURL:(NSURL*)url {
    
    FMAssert(!_colorSpace);
    
    CGImageSourceRef imageSourceRef = CGImageSourceCreateWithURL((__bridge CFURLRef)url, nil);
    
    if (!imageSourceRef) {
        NSLog(@"Could not read colorspace from %@", url);
        return ;
    }
    
    CGImageRef imageRef = CGImageSourceCreateImageAtIndex(imageSourceRef, 0, (__bridge CFDictionaryRef)[NSDictionary dictionary]);
    
    CFRelease(imageSourceRef);
    
    _colorSpace = CGColorSpaceRetain(CGImageGetColorSpace(imageRef));

    // If the file is CMYK, hold on to its color space for converting the channel data,
    // but composite in RGB - our bitmap contexts are all RGBA.
    if (_colorSpace && CGColorSpaceGetModel(_colorSpace) == kCGColorSpaceModelCMYK) {
        _sourceCMYKColorSpace = _colorSpace;
        _colorSpace = nil;
    }
    else if (_colorSpace && CGColorSpaceGetModel(_colorSpace) == kCGColorSpaceModelMonochrome) {
        _sourceGrayscaleColorSpace = _colorSpace;
        _colorSpace = nil;
    }

    CGImageRelease(imageRef);
}

- (CGColorSpaceRef)sourceCMYKColorSpace {

    if (!_sourceCMYKColorSpace && _iccProfile) {
        CGColorSpaceRef cs = CGColorSpaceCreateWithICCData((__bridge CFDataRef)_iccProfile);
        if (cs && CGColorSpaceGetModel(cs) == kCGColorSpaceModelCMYK) {
            _sourceCMYKColorSpace = cs;
        }
        else if (cs) {
            CGColorSpaceRelease(cs);
        }
    }

    if (!_sourceCMYKColorSpace) {
        _sourceCMYKColorSpace = CGColorSpaceCreateDeviceCMYK();
    }

    return _sourceCMYKColorSpace;
}

- (CGColorSpaceRef)sourceGrayscaleColorSpace {

    if (!_sourceGrayscaleColorSpace && _iccProfile) {
        CGColorSpaceRef cs = CGColorSpaceCreateWithICCData((__bridge CFDataRef)_iccProfile);
        if (cs && CGColorSpaceGetModel(cs) == kCGColorSpaceModelMonochrome) {
            _sourceGrayscaleColorSpace = cs;
        }
        else if (cs) {
            CGColorSpaceRelease(cs);
        }
    }

    if (!_sourceGrayscaleColorSpace) {
        _sourceGrayscaleColorSpace = CGColorSpaceCreateWithName(kCGColorSpaceGenericGray);
    }

    return _sourceGrayscaleColorSpace;
}

- (BOOL)readLayersFromStream:(FMPSDStream *)stream error:(NSError *__autoreleasing *)err {
    
    int layerCt = (int16_t)[stream readInt16]; // Layer count. If it is a negative number, its absolute value is the number of layers and the first alpha channel contains the transparency data for the merged result.
    
    layerCt = abs(layerCt);
    
    FMPSDDebug(@"layer count: %d", layerCt);
    
    if (layerCt) {
        
        NSMutableArray *layers = [NSMutableArray array];
        
        for (int i = 0; i < layerCt; i++) {
            
            FMPSDLayer *layer = [FMPSDLayer layerWithStream:stream psd:self error:err];
            
            if (layer) {
                [layers addObject:layer];
            }
            else {
                debug(@"Could not read layer %d", i);
                return NO;
            }
            
            
        }
        
        int idx = 0;
        for (FMPSDLayer *layer in layers) {
            NSError *layerError = nil;
            BOOL readImageData = NO;
            @autoreleasepool {
                readImageData = [layer readImageDataFromStream:stream lineLengths:nil needReadPlanInfo:YES error:&layerError];
            }
            if (!readImageData) {
                NSLog(@"Could not read data for layer #%d '%@'", idx, [layer layerName]);
                if (err) {
                    *err = layerError;
                }
                return NO;
            }
        }
        
        _baseLayerGroup = [FMPSDLayer baseLayer];
        
        FMPSDLayer *currentGroup = _baseLayerGroup;
        
        // now organize the groups.
        for (FMPSDLayer *layer in [layers reverseObjectEnumerator]) {
            
            //debug(@"[layer dividerType]: %d", [layer dividerType]);
            
            switch ([layer dividerType]) {
                
                case FMPSDLayerTypeNormal:
                    debug(@"NORMAL %@", [layer layerName]);
                    [currentGroup addLayerToGroup:layer];
                    break;
                case FMPSDLayerTypeFolder:
                    debug(@"FOLDER %@", [layer layerName]);
                    [layer setIsGroup:YES];
                    [currentGroup addLayerToGroup:layer];
                    [layer setParent:currentGroup];
                    
                    currentGroup = layer;
                    
                    break;
                case FMPSDLayerTypeHidden:
                    debug(@"HIDDEN %@", [layer layerName]);
                    
                    currentGroup = [currentGroup parent];
                    
                    break;
                    
                default:
                    debug(@"[layer dividerType]: %d", [layer dividerType]);
                    FMAssert(NO);
            }
            
        }
        
        [_baseLayerGroup printTree:@""];
        
    }
    
    return YES;
}

- (void)readGuidesFromData:(NSData*)data {

    // Grid and guides information: 4 byte version (1), 8 bytes of grid cycle info (horizontal, vertical),
    // a 4 byte guide count, then 5 bytes for each guide: a 4 byte location in 1/32 pixel increments and
    // a 1 byte direction (0 = vertical, 1 = horizontal).

    if ([data length] < 16) {
        return;
    }

    FMPSDStream *guideStream = [FMPSDStream PSDStreamForReadingData:data];

    uint32_t version = [guideStream readInt32];

    if (version != 1) {
        FMPSDDebug(@"Unknown grid and guides version: %d", version);
        return;
    }

    [guideStream skipLength:8]; // grid cycle, which we don't use.

    uint32_t guideCount = [guideStream readInt32];

    NSMutableArray *guides = [NSMutableArray array];

    for (uint32_t i = 0; i < guideCount; i++) {

        if (![guideStream hasLengthToRead:5]) {
            break;
        }

        int32_t location  = [guideStream readSInt32];
        uint8_t direction = [guideStream readInt8];

        FMPSDGuide *guide = [FMPSDGuide new];
        [guide setLocation:location / 32.0];
        [guide setIsVertical:direction == 0];

        FMPSDDebug(@"Guide: %@", guide);

        [guides addObject:guide];
    }

    [self setGuides:guides];
}

- (NSData*)guidesData {

    FMPSDStream *writeStream = [FMPSDStream PSDStreamForWritingToMemory];

    [writeStream writeInt32:1];   // version
    [writeStream writeInt32:576]; // horizontal grid cycle. Photoshop always writes 576.
    [writeStream writeInt32:576]; // vertical grid cycle.
    [writeStream writeInt32:(uint32_t)[_guides count]];

    for (FMPSDGuide *guide in _guides) {
        [writeStream writeSInt32:(int32_t)lround([guide location] * 32.0)];
        [writeStream writeInt8:[guide isVertical] ? 0 : 1];
    }

    NSData *d = [writeStream outputData];

    [writeStream close];

    return d;
}

- (NSArray<NSString*>*)alphaChannelNamesFromPascalData:(NSData*)data {

    // A series of pascal strings, with no padding between them.
    NSMutableArray *names = [NSMutableArray array];
    const uint8_t *bytes = [data bytes];
    NSUInteger length = [data length];
    NSUInteger idx = 0;

    while (idx < length) {

        uint8_t nameLength = bytes[idx++];

        if (nameLength == 0 && idx == length) { // resource padding.
            break;
        }

        if (nameLength > length - idx) {
            break;
        }

        NSString *name = [[NSString alloc] initWithBytes:bytes + idx length:nameLength encoding:NSMacOSRomanStringEncoding];
        [names addObject:name ? name : @""];

        idx += nameLength;
    }

    return names;
}

- (NSArray<NSString*>*)alphaChannelNamesFromUnicodeData:(NSData*)data {

    // A series of unicode strings: a 4 byte character count, then UTF-16 big endian characters (usually ending in a null).
    NSMutableArray *names = [NSMutableArray array];
    FMPSDStream *nameStream = [FMPSDStream PSDStreamForReadingData:data];

    while ([nameStream hasLengthToRead:4]) {

        uint32_t charCount = [nameStream readInt32];

        if (![nameStream hasLengthToRead:(NSUInteger)charCount * 2]) {
            break;
        }

        NSMutableString *name = [NSMutableString string];
        for (uint32_t i = 0; i < charCount; i++) {
            unichar c = [nameStream readInt16];
            if (c) {
                [name appendFormat:@"%C", c];
            }
        }

        [names addObject:name];
    }

    return names;
}

- (void)nameExtraChannels {

    NSUInteger extraCount = [_extraChannels count];

    if (!extraCount) {
        return;
    }

    // The alpha names cover every channel past the color channels, except for the merged transparency if there is one.
    // The extra channels are always the last ones, since the composite reader reads them all in order.
    NSInteger colorCount = _colorMode == FMPSDCMYKMode ? 4 : (_colorMode == FMPSDGrayscaleMode ? 1 : 3);
    NSInteger nonColorCount = _channels - colorCount;
    NSInteger transparencyCount = nonColorCount - (NSInteger)[_alphaChannelNames count];
    NSInteger firstExtraChannel = _channels - (NSInteger)extraCount;

    for (NSUInteger i = 0; i < extraCount; i++) {

        NSInteger channelIndex = firstExtraChannel + (NSInteger)i;
        NSInteger nameIndex = channelIndex - colorCount - transparencyCount;

        NSString *name = nil;
        if (transparencyCount >= 0 && nameIndex >= 0 && nameIndex < (NSInteger)[_alphaChannelNames count]) {
            name = [_alphaChannelNames objectAtIndex:nameIndex];
        }

        if (![name length]) {
            name = [NSString stringWithFormat:@"Channel %ld", (long)channelIndex + 1];
        }

        [[_extraChannels objectAtIndex:i] setLayerName:name];
    }
}

- (BOOL)readDataAtURL:(NSURL*)url error:(NSError *__autoreleasing *)err {

    FMPSDDebug(@"Opening stream at %@", [url path]);
    
    [self loadColorSpaceFromURL:url];
    
    FMPSDStream *stream = [FMPSDStream PSDStreamForReadingURL:url];
    
    
    if (![stream hasLengthToRead:4]) { // makes sure there's actually a minimum amount of data in this file.
        
        NSLog(@"Empty PSD file");
        if (err) {
            *err = [NSError errorWithDomain:@"8BPS" code:1 userInfo:@{NSLocalizedDescriptionKey: @"Empty PSD file"}];
        }
        
        return NO;
    }
    
    // make sure it's a psd file, or at least has the right signature.
    uint32_t sig;
    if ((sig = [stream readInt32]) != '8BPS') {
        
        NSString *s = [NSString stringWithFormat:@"%s:%d invalid start signature '%@'", __FUNCTION__, __LINE__, FMPSDStringForHFSTypeCode(sig)];
        NSLog(@"%@", s);
        if (err) {
            *err = [NSError errorWithDomain:@"8BPS" code:1 userInfo:[NSDictionary dictionaryWithObject:s forKey:NSLocalizedDescriptionKey]];
        }
        
        return NO;
    }
    
    _version = [stream readInt16];
    FMPSDDebug(@"Version %d", _version);
    
    if (_version != 1 && _version != 2) { // 2 is PSB.
        NSLog(@"Not a valid psd, version number is wrong (%d)", _version);
        return NO;
    }
    
    // reserved stuff that we just ignore
    char _reserved[6];
    [stream readChars:_reserved maxLength:6];
    
    _channels   = [stream readInt16];
    
    _height     = [stream readInt32];
    _width      = [stream readInt32];
    
    _depth      = [stream readInt16];
    _colorMode  = [stream readInt16];
    
    uint16_t minimumChannels = _colorMode == FMPSDGrayscaleMode ? 1 : 3;
    uint32_t maxDimension = [self isLargeDocument] ? 300000 : 30000;
    if (_channels < minimumChannels || _channels > FMPSDMaxChannels || !_width || !_height || _width > maxDimension || _height > maxDimension) {
        if (err) {
            *err = [NSError errorWithDomain:@"8BPS" code:1 userInfo:@{NSLocalizedDescriptionKey: @"Unsupported PSD dimensions or channel count."}];
        }
        return NO;
    }
    
    FMPSDDebug(@"_channels:  %d", _channels);
    FMPSDDebug(@"_height:    %d", _height);
    FMPSDDebug(@"_width:     %d", _width);
    FMPSDDebug(@"_depth:     %d", _depth);
    FMPSDDebug(@"_colorMode: %d", _colorMode);
    
    BOOL supportedMode = (_colorMode == FMPSDRGBMode && (_depth == 8 || _depth == 16 || _depth == 32)) ||
                         (_colorMode == FMPSDGrayscaleMode && (_depth == 8 || _depth == 16)) ||
                         (_colorMode == FMPSDCMYKMode && (_depth == 8 || _depth == 16));

    if (!supportedMode) {
        NSLog(@"Unsupported color mode (%d)", _colorMode);
        if (err) {

            NSString *mode = @"";
            if (_colorMode == FMPSDCMYKMode) {
                mode = @"CMYK / "; // 8 bits per channel only.
            }
            else if (_colorMode == FMPSDGrayscaleMode) {
                mode = @"Grayscale / ";
            }
            else if (_colorMode == FMPSDIndexedMode) {
                mode = @"Indexed / ";
            }
            else if (_colorMode == FMPSDLabMode) {
                mode = @"LAB / ";
            }
            
            NSString *s = [NSString stringWithFormat:@"Unsupported color mode (%@%d)", mode, _colorMode];
            *err = [NSError errorWithDomain:@"8BPS" code:1 userInfo:[NSDictionary dictionaryWithObject:s forKey:NSLocalizedDescriptionKey]];
        }
        
        return NO;
    }
    
    uint32_t colorMapLen = [stream readInt32];
    _colormapData = [stream readDataOfLength:colorMapLen];
    
    
    FMPSDDebug(@"colorMapLen: %d", colorMapLen);
    
    // we're reading in the resource bits for the PSD file
    uint32_t length = [stream readInt32];
    long endLoc   = [stream location] + length;
    
    FMPSDDebug(@"doc resource length: %d", length);
    
    
    while ([stream location] < endLoc) {
        
        // Image Resource Blocks. 2, 2, variable pascal, 4, variable
                
        FMPSDCheck8BIMSig(sig, stream, err);
        
        uint16_t uID  = [stream readInt16];
        NSString *s = [stream readPascalString];
        
        // Actual size of resource data that follows
        uint32_t sizeofdata = [stream readInt32];
        
        FMPSDDebug(@" + %d '%@' len: %d", uID, s, sizeofdata);
        
        // resource data must be even
        if(sizeofdata & 0x01) {
            sizeofdata ++;
        }
        
        if (uID == 1005) { // resolution info (search on 0x3ed as well for info).
            NSData *d = [stream readDataOfLength:sizeofdata];
            
            if ([d length] == 16) {
                FMPSDStream *resInfoStream = [FMPSDStream PSDStreamForReadingData:d];
                
                int32_t  horResolutionInt   = [resInfoStream readSInt32];
                uint16_t horResolutionUnit  = [resInfoStream readInt16]; // 1 is ppinch, 2 is ppcentimeter
                uint16_t widthUnit          = [resInfoStream readInt16]; // 1 in, 2 cm, 3 pt, 4 picas, 5 columns
                int32_t  vertResolutionInt  = [resInfoStream readSInt32];
                uint16_t vertResolutionUnit = [resInfoStream readInt16];
                uint16_t heightUnit         = [resInfoStream readInt16];
                
                (void)horResolutionUnit; // This is informational only. FMPSD doesn't capture this info.
                (void)vertResolutionUnit;
                (void)heightUnit;
                (void)widthUnit;
                
                float horResolution  = horResolutionInt  / 65536.0;
                float vertResolution = vertResolutionInt / 65536.0;
                
                (void)vertResolution;
                _dpi = horResolution;
            }
            
        }
        else if (uID == 1039) { // icc profile.
            _iccProfile = [stream readDataOfLength:sizeofdata];
        }
        else if (uID == 1026) { // Layers group information.
            //debug(@"[Layers group information]: '%@'", [stream readDataOfLength:sizeofdata]);
            [stream skipLength:sizeofdata];
        }
        else if (uID == 1037) { // global light angle
            _globalLightAngle = [stream readSInt32];
            FMPSDDebug(@"Global light angle: %d", _globalLightAngle);
        }
        else if (uID == 1049 && sizeofdata == 4) { // global light altitude
            _globalLightAltitude = [stream readSInt32];
            FMPSDDebug(@"Global light altitude: %d", _globalLightAltitude);
        }
        else if (uID == 1050) { // slices
            _slices = [stream readDataOfLength:sizeofdata];
        }
        else if (uID == 1032) { // grid and guides information
            NSData *d = [stream readDataOfLength:sizeofdata];
            [self readGuidesFromData:d];
        }
        else if (uID == 1006) { // alpha channel names, as pascal strings
            NSData *d = [stream readDataOfLength:sizeofdata];
            if (!_alphaChannelNames) { // The unicode names win if we've already read them.
                _alphaChannelNames = [self alphaChannelNamesFromPascalData:d];
            }
        }
        else if (uID == 1045) { // alpha channel names, as unicode strings
            NSData *d = [stream readDataOfLength:sizeofdata];
            _alphaChannelNames = [self alphaChannelNamesFromUnicodeData:d];
        }
        else {
            [stream skipLength:sizeofdata];
        }
    }
    
    FMAssert(endLoc == [stream location]);
    
    // Layer and Mask Information Section
    uint64_t layerAndMaskInformationSectionLength = [self readLengthFromStream:stream];
    long pos = [stream location];
    if (![stream hasLengthToRead:layerAndMaskInformationSectionLength]) {
        return NO;
    }
    
    FMPSDDebug(@"layer and mask info length: %llu", layerAndMaskInformationSectionLength);
    
    if (layerAndMaskInformationSectionLength > 0) {
        
        uint64_t layerInfoLen = [self readLengthFromStream:stream]; // Length of the layers info section, rounded up to a multiple of 2
        long layerInfoStart = [stream location];
        
        if ((layerInfoLen & 0x01) != 0) {
            layerInfoLen++;
        }
        
        FMPSDDebug(@"layerInfoLen length: %llu", layerInfoLen);
        
        if (layerInfoLen > 0) {
            
            if (![self readLayersFromStream:stream error:err]) {
                return NO;
            }
            
        }
        
        long layerInfoEnd = layerInfoStart + layerInfoLen;
        long sectionEnd = pos + layerAndMaskInformationSectionLength;
        if (layerInfoEnd > sectionEnd || [stream location] > layerInfoEnd) {
            return NO;
        }
        [stream seekToLocation:layerInfoEnd];
        
        if (sectionEnd - [stream location] >= 4) {
            uint32_t globalMaskSize = [stream readInt32];
            if (globalMaskSize > sectionEnd - [stream location]) {
                return NO;
            }
            [stream skipLength:globalMaskSize];
        }
        
        // High depth documents store their layer records and channels in Lr16 or Lr32.
        while (sectionEnd - [stream location] >= 12) {
            uint32_t signature = [stream readInt32];
            uint32_t key = [stream readInt32];
            uint64_t sectionLength = [self readLengthFromStream:stream taggedBlockSignature:signature key:key];
            if ((signature != '8BIM' && signature != '8B64') || sectionLength > (uint64_t)(sectionEnd - [stream location])) {
                return NO;
            }
            long blockEnd = [stream location] + sectionLength;
            if (((key == 'Lr16' && _depth == 16) || (key == 'Lr32' && _depth == 32)) && sectionLength >= 2) {
                if (![self readLayersFromStream:stream error:err] || [stream location] > blockEnd) {
                    return NO;
                }
            }
            else if (key == 'Patt' || key == 'Pat2' || key == 'Pat3') {
                NSArray *patterns = [FMPSDPattern patternsFromStream:stream length:sectionLength psd:self];
                [self setPatterns:[(_patterns ? _patterns : @[]) arrayByAddingObjectsFromArray:patterns]];
            }
            // Global tagged blocks are padded to a multiple of four bytes.
            long paddedEnd = blockEnd + ((4 - (sectionLength % 4)) % 4);
            [stream seekToLocation:MIN(paddedEnd, sectionEnd)];
        }
        [stream seekToLocation:sectionEnd];
    }
    
    FMPSDDebug(@"location when reading in composite: %ld", [stream location]);
    
    FMPSDLayer *layer = [FMPSDLayer layerWithSize:CGSizeMake(_width, _height) psd:self];
    
    [layer setChannels:_channels];
    [layer setupChannelIdsForCompositeRead];
    
    // rgba for composites
    
    uint16_t encoding = [stream readInt16];
    if (![layer readCompositeImageDataFromStream:stream encoding:encoding error:err]) {
        return NO;
    }

    [self nameExtraChannels];

    if (![[_baseLayerGroup layers] count]) {
        [layer setLayerName:@"Background"];
        [_baseLayerGroup addLayerToGroup:layer];
    }
    
    [self setCompositeLayer:layer];
    
    return YES;
}

- (NSData*)PSDData {
    
    FMPSDStream *stream = [FMPSDStream PSDStreamForWritingToMemory];
    
    [self writeToPSDStream:stream];
    
    return [stream outputData];
}

- (void)writeToFile:(NSURL*)fileURL {
    
    FMPSDStream *stream = [FMPSDStream PSDStreamForWritingToURL:fileURL];
    
    [self writeToPSDStream:stream];
}

- (void)writeToPSDStream:(FMPSDStream*)stream {
    
    _channels = 4; // we're always 4.  sorry about that!
    
    // File Header Section
    
    [stream writeInt32:'8BPS']; // sig
    [stream writeInt16:1]; // version
    
    // now we write 6 bytes of reserved nothing.
    [stream writeInt32:0];
    [stream writeInt16:0];
    
    [stream writeInt16:_channels]; // channels
    [stream writeInt32:_height]; // height
    [stream writeInt32:_width]; // width
    
    [stream writeInt16:_depth];
    [stream writeInt16:FMPSDRGBMode];
    
    
    // Color Mode Data Section
    
    [stream writeInt32:0]; // colormap data.
    //[stream writeDataWithLengthHeader:_colormapData];
    
    
    // Image Resources Section
    
    {   // time for the image resource blocks!
        FMPSDStream *resourceInfoStream = [FMPSDStream PSDStreamForWritingToMemory];
        
        [resourceInfoStream writeInt32:'8BIM'];
        [resourceInfoStream writeInt16:1039]; // ICC Profile
        [resourceInfoStream writePascalString:@"" withPadding:2];
        [resourceInfoStream writeDataWithLengthHeader:[self iccProfile]];
        
        [resourceInfoStream writeInt32:'8BIM'];
        [resourceInfoStream writeInt16:1005]; // resolution info.
        [resourceInfoStream writePascalString:@"" withPadding:2];
        [resourceInfoStream writeDataWithLengthHeader:[self resoultionData]];
        
        if (_slices) {
            [resourceInfoStream writeInt32:'8BIM'];
            [resourceInfoStream writeInt16:1050]; // slices info
            [resourceInfoStream writePascalString:@"" withPadding:2];
            [resourceInfoStream writeDataWithLengthHeader:_slices];
        }

        if ([_guides count]) {
            NSData *guidesData = [self guidesData];

            [resourceInfoStream writeInt32:'8BIM'];
            [resourceInfoStream writeInt16:1032]; // grid and guides information
            [resourceInfoStream writePascalString:@"" withPadding:2];
            [resourceInfoStream writeDataWithLengthHeader:guidesData];

            // resource data must be even.
            if ([guidesData length] & 0x01) {
                [resourceInfoStream writeInt8:0];
            }
        }

        [resourceInfoStream writeInt32:'8BIM'];
        [resourceInfoStream writeInt16:1026]; // layer group info
        [resourceInfoStream writePascalString:@"" withPadding:2];
        
        FMPSDStream *groupInfo = [FMPSDStream PSDStreamForWritingToMemory];
        
        for (int i = 0; i < [_baseLayerGroup countOfSubLayers]; i++) {
            [groupInfo writeInt16:0];
        }
        [resourceInfoStream writeDataWithLengthHeader:[groupInfo outputData]];
        [groupInfo close];

        [stream writeDataWithLengthHeader:[resourceInfoStream outputData]];
        [resourceInfoStream close];
    }
    
    
    // Layer and Mask Information Section
    
    FMPSDStream *layerAndGlobalMaskStream = [FMPSDStream PSDStreamForWritingToMemory];
    
    {
        FMPSDStream *layerInfoStream = [FMPSDStream PSDStreamForWritingToMemory];
        
        // the number of layers.
        [layerInfoStream writeSInt16:[_baseLayerGroup countOfSubLayers]];
        
        for (FMPSDLayer *layer in [[_baseLayerGroup layers] reverseObjectEnumerator]) {
            [layer writeLayerInfoToStream:layerInfoStream];
        }
        
        for (FMPSDLayer *layer in [[_baseLayerGroup layers] reverseObjectEnumerator]) {
            [layer writeImageDataToStream:layerInfoStream];
        }
        
        // Length of the layers info section is rounded up to a multiple of 2.
        while ([[layerInfoStream outputData] length] % 2 != 0) {
            [layerInfoStream writeInt8:0];
        }
        
        [layerAndGlobalMaskStream writeDataWithLengthHeader:[layerInfoStream outputData]];
        [layerInfoStream close];
    }
    
    [layerAndGlobalMaskStream writeInt32:0]; // Length of global layer mask info section.
    //[layerAndGlobalMaskStream writeInt32:0]; // apple seems to get away with this.
    
    /*
    [layerAndGlobalMaskStream writeInt16:0];  // Overlay color space (undocumented).
    [layerAndGlobalMaskStream writeInt64:0]; // 4 * 2 byte color components
    [layerAndGlobalMaskStream writeInt16:100]; // Opacity. 0 = transparent, 100 = opaque.
    [layerAndGlobalMaskStream writeInt8:0]; // Kind.
    [layerAndGlobalMaskStream writeInt8:0]; // filler
    */
    
    [stream writeDataWithLengthHeader:[layerAndGlobalMaskStream outputData]];
    layerAndGlobalMaskStream = nil;
    
    
    // Image Data Section
    
    FMPSDLayer *composite = [FMPSDLayer layerWithSize:CGSizeMake(_width, _height) psd:self];
    
    if (_savingCompositeImageRef) {
        [composite setImage:_savingCompositeImageRef];
    }
    else {
        CIImage *img = [self compositeCIImage];
        
        CIContext *ctx = [[CIContext alloc] init];
        
        CGImageRef ref = [ctx createCGImage:img fromRect:CGRectMake(0, 0, _width, _height)];
        
        [composite setImage:ref];
        
        CGImageRelease(ref);
    }
    
    [stream writeInt16:0];
    [composite setIsComposite:YES];
    [composite writeImageDataToStream:stream];
    
    [stream close];
    
}

- (uint16_t)version {
    return _version;
}

- (BOOL)isLargeDocument {
    return _version == 2;
}

- (uint64_t)readLengthFromStream:(FMPSDStream*)stream {
    return [self isLargeDocument] ? [stream readInt64] : [stream readInt32];
}

- (uint64_t)readLengthFromStream:(FMPSDStream*)stream taggedBlockSignature:(uint32_t)signature key:(uint32_t)key {
    
    if ([self isLargeDocument]) {
        
        // The spec only lists the keys below, but Photoshop also writes other blocks (like 'cinf') with 8 byte lengths,
        // and marks all of them with an '8B64' signature.
        if (signature == '8B64') {
            return [stream readInt64];
        }
        
        switch (key) {
            case 'LMsk': case 'Lr16': case 'Lr32': case 'Layr': case 'Mt16': case 'Mt32': case 'Mtrn':
            case 'Alph': case 'FMsk': case 'lnk2': case 'FEid': case 'FXid': case 'PxSD':
                return [stream readInt64];
            default:
                break;
        }
    }
    
    return [stream readInt32];
}

- (uint32_t)readRowLengthFromStream:(FMPSDStream*)stream {
    return [self isLargeDocument] ? [stream readInt32] : [stream readInt16];
}

- (size_t)rowLengthSize {
    return [self isLargeDocument] ? 4 : 2;
}

- (CGFloat)encodedColorComponent:(CGFloat)component {
    
    if (_depth != 32) {
        return component;
    }
    
    // The sRGB transfer function.
    component = MIN(MAX(component, 0.0), 1.0);
    
    if (component <= 0.0031308) {
        return component * 12.92;
    }
    
    return 1.055 * pow(component, 1.0 / 2.4) - 0.055;
}

- (uint16_t)channels {
    return _channels;
}

- (void)setSavingCompositeImageRef:(CGImageRef)img {
    if (img) {
        CGImageRetain(img);
    }
    
    if (_savingCompositeImageRef) {
        CGImageRelease(_savingCompositeImageRef);
    }
    
    _savingCompositeImageRef = img;
    
}

- (CIImage*)compositeCIImage {
    
    CIImage *i = [[CIImage emptyImage] imageByCroppingToRect:CGRectMake(0, 0, _width, _height)];
    
    
    CIFilter *sourceOver = [CIFilter filterWithName:@"CISourceOverCompositing"];
    [sourceOver setValue:[_baseLayerGroup CIImageForComposite] forKey:kCIInputImageKey];
    [sourceOver setValue:i forKey:kCIInputBackgroundImageKey];
    
    i = [sourceOver valueForKey:kCIOutputImageKey];
    
    return i;
    
}

+ (void)printDebugInfoForFileAtURL:(NSURL*)fileURL {
    
    FMPSD *psd = [[self alloc] init];
    
    FMPSDPrintDebugInfo = YES;
    
    NSError *err = nil;
    
    if (![psd readDataAtURL:fileURL error:&err]) {
        NSLog(@"Not a valid PSD!");
        NSLog(@"err: %@", err);
        return;
    }
    
    
    NSLog(@"channels: %d", [psd channels]);
    NSLog(@"depth: %d", [psd depth]);
    NSLog(@"colorMode: %d", [psd colorMode]);
    NSLog(@"width: %d", [psd width]);
    NSLog(@"height: %d", [psd height]);
    NSLog(@"version: %d", [psd version]);
    NSLog(@"first group layer count: %ld", (unsigned long) [[[psd baseLayerGroup] layers] count]);
    
}

@end


void FMPSDDebug(NSString *format, ...) {
    if (FMPSDPrintDebugInfo) {
        va_list args;
        va_start(args, format);
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wincompatible-pointer-types"
        NSString *body =  [[NSString alloc] initWithFormat:format arguments:args];
#pragma clang diagnostic pop
        fprintf(stdout,"%s\n",[body UTF8String]);
        
        //NSLog(format, args);
        
        va_end(args);
    }
}
