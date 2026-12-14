//
//  FMPSDPattern.m
//  fmpsd
//
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import "FMPSDPattern.h"
#import "FMPSD.h"
#import "FMPSDStream.h"
#import "FMPSDUtils.h"

// Image modes, as the file stores them.
enum {
    FMPSDPatternModeGrayscale = 1,
    FMPSDPatternModeIndexed   = 2,
    FMPSDPatternModeRGB       = 3,
    FMPSDPatternModeCMYK      = 4,
};

// PackBits, without writing past dst's length or reading past src's. Returns NO when the data runs out early.
static BOOL FMPSDPatternUnpackBits(const uint8_t *src, size_t srcLength, uint8_t *dst, size_t dstLength) {
    
    size_t s = 0;
    size_t d = 0;
    
    while (d < dstLength && s < srcLength) {
        
        int8_t n = (int8_t)src[s++];
        
        if (n >= 0) {
            
            size_t count = (size_t)n + 1;
            if (s + count > srcLength || d + count > dstLength) {
                return NO;
            }
            
            memcpy(dst + d, src + s, count);
            s += count;
            d += count;
        }
        else if (n != -128) {
            
            size_t count = (size_t)(1 - n);
            if (s >= srcLength || d + count > dstLength) {
                return NO;
            }
            
            memset(dst + d, src[s++], count);
            d += count;
        }
    }
    
    return d == dstLength;
}

@interface FMPSDPattern () {
    CGImageRef _image;
}

@property (assign) uint32_t mode;
@property (strong) NSData *colorTable;              // 256 RGB triples, for indexed patterns.
@property (strong) NSArray<NSData *> *channels;     // Each width * height bytes, 8 bits per channel.
@property (strong) NSData *alpha;                   // The same, or nil.

@end

@implementation FMPSDPattern

- (void)dealloc {
    
    if (_image) {
        CGImageRelease(_image);
    }
}

// One channel of the virtual memory array list: 8 bits per pixel, width * height bytes. Returns nil for a channel that
// wasn't written. *ok is set to NO if the data is bad.
+ (NSData *)readChannelFromStream:(FMPSDStream *)stream end:(long)end width:(uint32_t)width height:(uint32_t)height ok:(BOOL *)ok {
    
    if (end - [stream location] < 4) {
        *ok = NO;
        return nil;
    }
    
    uint32_t written = [stream readInt32];
    if (!written) {
        return nil;
    }
    
    if (end - [stream location] < 4) {
        *ok = NO;
        return nil;
    }
    
    uint32_t length = [stream readInt32];
    if (!length) {
        return nil;
    }
    
    long channelEnd = [stream location] + length;
    if (channelEnd > end || length < 23) {
        *ok = NO;
        return nil;
    }
    
    uint32_t depth   = [stream readInt32];
    uint32_t top     = [stream readInt32];
    uint32_t left    = [stream readInt32];
    uint32_t bottom  = [stream readInt32];
    uint32_t right   = [stream readInt32];
    [stream readInt16]; // The depth again.
    uint8_t compression = [stream readInt8];
    
    uint32_t channelWidth  = right > left ? right - left : 0;
    uint32_t channelHeight = bottom > top ? bottom - top : 0;
    
    if ((depth != 8 && depth != 16) || channelWidth != width || channelHeight != height || compression > 1) {
        FMPSDDebug(@"Unsupported pattern channel: depth %d, %dx%d, compression %d", depth, channelWidth, channelHeight, compression);
        *ok = NO;
        [stream seekToLocation:channelEnd];
        return nil;
    }
    
    size_t bytesPerSample = depth / 8;
    size_t rowBytes = (size_t)width * bytesPerSample;
    NSMutableData *samples = [NSMutableData dataWithLength:rowBytes * height];
    NSData *data = [stream readDataOfLength:(NSUInteger)(channelEnd - [stream location])];
    const uint8_t *bytes = [data bytes];
    size_t dataLength = [data length];
    
    if (compression == 0) {
        
        if (dataLength < [samples length]) {
            *ok = NO;
            return nil;
        }
        
        memcpy([samples mutableBytes], bytes, [samples length]);
    }
    else {
        
        // A two byte count for each row, then the rows.
        size_t offset = (size_t)height * 2;
        if (dataLength < offset) {
            *ok = NO;
            return nil;
        }
        
        for (uint32_t row = 0; row < height; row++) {
            
            size_t count = ((size_t)bytes[row * 2] << 8) | bytes[row * 2 + 1];
            
            if (offset + count > dataLength || !FMPSDPatternUnpackBits(bytes + offset, count, (uint8_t *)[samples mutableBytes] + row * rowBytes, rowBytes)) {
                *ok = NO;
                return nil;
            }
            
            offset += count;
        }
    }
    
    if (depth == 8) {
        return samples;
    }
    
    // 16 bits, big endian, down to 8.
    NSMutableData *eight = [NSMutableData dataWithLength:(size_t)width * height];
    const uint8_t *wide = [samples bytes];
    uint8_t *narrow = [eight mutableBytes];
    
    for (size_t i = 0; i < (size_t)width * height; i++) {
        narrow[i] = wide[i * 2];
    }
    
    return eight;
}

+ (FMPSDPattern *)patternFromStream:(FMPSDStream *)stream end:(long)end psd:(FMPSD *)psd {
    
    if (end - [stream location] < 16) {
        return nil;
    }
    
    uint32_t version = [stream readInt32];
    uint32_t mode    = [stream readInt32];
    uint16_t height  = [stream readInt16];
    uint16_t width   = [stream readInt16];
    
    if (version != 1 || !width || !height) {
        return nil;
    }
    
    // The name, as a count of UTF-16 characters (with a terminating zero) and the characters.
    uint32_t nameLength = [stream readInt32];
    if ((long)nameLength * 2 > end - [stream location]) {
        return nil;
    }
    
    NSData *nameData = [stream readDataOfLength:nameLength * 2];
    NSString *name = [[NSString alloc] initWithData:nameData encoding:NSUTF16BigEndianStringEncoding];
    name = [name stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"\0"]];
    
    if (end - [stream location] < 1) {
        return nil;
    }
    
    uint8_t identifierLength = [stream readInt8];
    if (identifierLength > end - [stream location]) {
        return nil;
    }
    
    NSData *identifierData = [stream readDataOfLength:identifierLength];
    NSString *identifier = [[NSString alloc] initWithData:identifierData encoding:NSASCIIStringEncoding];
    
    NSData *colorTable = nil;
    if (mode == FMPSDPatternModeIndexed) {
        
        if (end - [stream location] < 768) {
            return nil;
        }
        
        colorTable = [stream readDataOfLength:768];
    }
    
    // The virtual memory array list.
    if (end - [stream location] < 32) {
        return nil;
    }
    
    uint32_t listVersion = [stream readInt32];
    uint32_t listLength  = [stream readInt32];
    long listEnd = [stream location] + listLength;
    
    if (listVersion != 3 || listEnd > end) {
        return nil;
    }
    
    [stream skipLength:16]; // The bounds, the same as the pattern's size.
    uint32_t channelCount = [stream readInt32];
    
    NSUInteger colorChannels = 0;
    switch (mode) {
        case FMPSDPatternModeGrayscale:
        case FMPSDPatternModeIndexed:
            colorChannels = 1;
            break;
        case FMPSDPatternModeRGB:
            colorChannels = 3;
            break;
        case FMPSDPatternModeCMYK:
            colorChannels = 4;
            break;
        default:
            FMPSDDebug(@"Unsupported pattern mode %d for '%@'", mode, name);
            return nil;
    }
    
    // The channels that were written, in order. The first ones are the colors, and one after them is the transparency.
    NSMutableArray *written = [NSMutableArray array];
    BOOL ok = YES;
    
    for (uint32_t i = 0; i < channelCount + 2 && ok && [stream location] < listEnd; i++) {
        
        NSData *channel = [self readChannelFromStream:stream end:listEnd width:width height:height ok:&ok];
        
        if (channel) {
            [written addObject:channel];
        }
    }
    
    if (!ok || [written count] < colorChannels) {
        FMPSDDebug(@"Couldn't read the pixels of pattern '%@'", name);
        return nil;
    }
    
    FMPSDPattern *pattern = [FMPSDPattern new];
    [pattern setPsd:psd];
    [pattern setName:name];
    [pattern setIdentifier:identifier];
    [pattern setSize:CGSizeMake(width, height)];
    [pattern setMode:mode];
    [pattern setColorTable:colorTable];
    [pattern setChannels:[written subarrayWithRange:NSMakeRange(0, colorChannels)]];
    [pattern setAlpha:[written count] > colorChannels ? [written objectAtIndex:colorChannels] : nil];
    
    return pattern;
}

+ (NSArray<FMPSDPattern *> *)patternsFromStream:(FMPSDStream *)stream length:(uint64_t)length psd:(FMPSD *)psd {
    
    NSMutableArray *patterns = [NSMutableArray array];
    long end = [stream location] + (long)length;
    
    while (end - [stream location] >= 4) {
        
        uint32_t patternLength = [stream readInt32];
        long patternEnd = [stream location] + patternLength;
        
        if (!patternLength || patternEnd > end) {
            break;
        }
        
        FMPSDPattern *pattern = [self patternFromStream:stream end:patternEnd psd:psd];
        if (pattern) {
            FMPSDDebug(@"Pattern '%@' (%@), %.0fx%.0f", [pattern name], [pattern identifier], [pattern size].width, [pattern size].height);
            [patterns addObject:pattern];
        }
        
        // Each pattern is padded to a multiple of four bytes.
        [stream seekToLocation:MIN(patternEnd + ((4 - (patternLength % 4)) % 4), end)];
    }
    
    return patterns;
}

- (CGImageRef)image {
    
    if (_image) {
        return _image;
    }
    
    size_t width  = (size_t)_size.width;
    size_t height = (size_t)_size.height;
    size_t pixels = width * height;
    const uint8_t *alpha = [_alpha bytes];
    
    // Everything but CMYK becomes RGBA in the document's color space (or gray, for grayscale documents).
    if (_mode == FMPSDPatternModeCMYK) {
        
        // CMYK is stored inverted, and CGImages can't have CMYK with alpha, so the transparency is dropped.
        CGColorSpaceRef space = [_psd sourceCMYKColorSpace];
        if (!space) {
            return NULL;
        }
        
        NSMutableData *cmyk = [NSMutableData dataWithLength:pixels * 4];
        uint8_t *dst = [cmyk mutableBytes];
        
        for (NSUInteger c = 0; c < 4; c++) {
            
            const uint8_t *src = [[_channels objectAtIndex:c] bytes];
            for (size_t i = 0; i < pixels; i++) {
                dst[i * 4 + c] = 255 - src[i];
            }
        }
        
        CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)cmyk);
        _image = CGImageCreate(width, height, 8, 32, width * 4, space, (CGBitmapInfo)kCGImageAlphaNone, provider, NULL, NO, kCGRenderingIntentDefault);
        CGDataProviderRelease(provider);
        
        return _image;
    }
    
    BOOL gray = _mode == FMPSDPatternModeGrayscale;
    CGColorSpaceRef space = gray ? [_psd sourceGrayscaleColorSpace] : [_psd colorSpace];
    CGColorSpaceRef created = NULL;
    
    // A CMYK document's RGB pattern, say.
    if (space && CGColorSpaceGetModel(space) != (gray ? kCGColorSpaceModelMonochrome : kCGColorSpaceModelRGB)) {
        space = NULL;
    }
    
    if (!space) {
        created = gray ? CGColorSpaceCreateWithName(kCGColorSpaceGenericGrayGamma2_2) : CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        space = created;
    }
    
    size_t components = gray ? 2 : 4;
    NSMutableData *data = [NSMutableData dataWithLength:pixels * components];
    uint8_t *dst = [data mutableBytes];
    const uint8_t *table = [_colorTable bytes];
    
    for (size_t i = 0; i < pixels; i++) {
        
        uint8_t a = alpha ? alpha[i] : 255;
        
        if (gray) {
            dst[i * 2]     = (uint8_t)(((const uint8_t *)[[_channels firstObject] bytes])[i] * a / 255);
            dst[i * 2 + 1] = a;
            continue;
        }
        
        uint8_t r, g, b;
        
        if (_mode == FMPSDPatternModeIndexed) {
            
            // The table is all the reds, then all the greens, then all the blues.
            uint8_t index = ((const uint8_t *)[[_channels firstObject] bytes])[i];
            r = table ? table[index] : index;
            g = table ? table[256 + index] : index;
            b = table ? table[512 + index] : index;
        }
        else {
            r = ((const uint8_t *)[[_channels objectAtIndex:0] bytes])[i];
            g = ((const uint8_t *)[[_channels objectAtIndex:1] bytes])[i];
            b = ((const uint8_t *)[[_channels objectAtIndex:2] bytes])[i];
        }
        
        // Premultiplied.
        dst[i * 4]     = (uint8_t)(r * a / 255);
        dst[i * 4 + 1] = (uint8_t)(g * a / 255);
        dst[i * 4 + 2] = (uint8_t)(b * a / 255);
        dst[i * 4 + 3] = a;
    }
    
    CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)data);
    _image = CGImageCreate(width, height, 8, components * 8, width * components, space, (CGBitmapInfo)kCGImageAlphaPremultipliedLast, provider, NULL, NO, kCGRenderingIntentDefault);
    CGDataProviderRelease(provider);
    
    if (created) {
        CGColorSpaceRelease(created);
    }
    
    return _image;
}

@end
