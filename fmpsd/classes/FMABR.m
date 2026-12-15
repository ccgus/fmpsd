//
//  FMABR.m
//  fmpsd
//
//  Created by August Mueller on 8/8/14.
//  Copyright (c) 2014 Flying Meat Inc. All rights reserved.
//

#import "FMABR.h"
#import "FMPSD.h"
#import "FMPSDStream.h"
#import "FMPSDUtils.h"

extern BOOL FMPSDPrintDebugInfo;

// Photoshop's own max document dimension for PSD. Brushes are a lot smaller than this in practice.
#define FMABRMaxBrushDimension 30000

static NSError *FMABRError(NSString *description) {
    return [NSError errorWithDomain:@"8BPS" code:1 userInfo:@{NSLocalizedDescriptionKey: description}];
}

// PackBits decode of a single line. It won't read past srcLength or write past dstLength.
// Returns NO if the data would run past either end.
static BOOL FMABRDecodeRLELine(const char *src, size_t srcLength, char *dst, size_t dstLength) {
    
    size_t sindex = 0;
    size_t dindex = 0;
    
    while (sindex < srcLength) {
        
        int n = (int8_t)src[sindex++];
        
        if (n < 0) {
            
            n = 1 - n;
            
            if ((sindex >= srcLength) || (dindex + n > dstLength)) {
                return NO;
            }
            
            char b = src[sindex++];
            
            memset(dst + dindex, b, n);
            dindex += n;
        }
        else {
            
            n = n + 1;
            
            if ((sindex + n > srcLength) || (dindex + n > dstLength)) {
                return NO;
            }
            
            memcpy(dst + dindex, src + sindex, n);
            dindex += n;
            sindex += n;
        }
    }
    
    return YES;
}

@interface FMABR ()

@property (assign) uint16_t version;
@property (assign) uint16_t versionVersion;
@property (assign) uint16_t numberOfBrushes;

@end


@implementation FMABR

+ (id)brushesWithContetsOfURL:(NSURL*)fileURL error:(NSError *__autoreleasing *)err printDebugInfo:(BOOL)debugInfo {
    
    if (![[[NSFileManager alloc] init] fileExistsAtPath:[fileURL path]]) {
        
        if (err) {
            
            NSMutableDictionary *userInfo = [NSMutableDictionary dictionary];
            
            if (fileURL) {
                [userInfo setObject:fileURL forKey:NSURLErrorKey];
            }
            
            *err = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileReadNoSuchFileError userInfo:userInfo];
        }
        
        return nil;
    }
    
    
    FMABR *abr = [[self alloc] init];
    
    // FMPSDPrintDebugInfo is a global, so only change it for the length of this call and put it back when we're done.
    BOOL oldPrintDebugInfo = FMPSDPrintDebugInfo;
    
    // defaults write com.flyingmeat.Acorn4 FMPSDDebug 1
    FMPSDPrintDebugInfo = debugInfo || [[NSUserDefaults standardUserDefaults] boolForKey:@"FMPSDDebug"];
    
    // Not every failure in readDataAtURL: comes with an error, and exceptions don't either, so collect the error here and fill in a generic one if needed.
    NSError *readError = nil;
    BOOL success = NO;
    
    @try {
        success = [abr readDataAtURL:fileURL error:&readError];
    }
    @catch (NSException *exception) {
        NSLog(@"%@", exception);
        readError = FMABRError([NSString stringWithFormat:@"Could not read ABR file: %@", [exception reason]]);
    }
    @finally {
        FMPSDPrintDebugInfo = oldPrintDebugInfo;
    }
    
    if (!success) {
        
        debug(@"%s:%d Not a valid ABR, returning nil.", __FUNCTION__, __LINE__);
        
        if (err) {
            *err = readError ? readError : FMABRError(@"Not a valid ABR file");
        }
        
        return nil;
    }
    
    
    return abr;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [self setBrushes:[NSMutableArray array]];
    }
    return self;
}

- (FMPSBrush*)brushWithId:(NSString*)brushID {
    
    if (!brushID) {
        return nil;
    }
    
    for (FMPSBrush *b in [self brushes]) {
        
        if ([[b sampledDataID] isEqualToString:brushID]) {
            return b;
        }
        
    }
    
    
    return nil;
    
}

- (BOOL)readDataAtURL:(NSURL*)url error:(NSError *__autoreleasing *)err {
    
    /*
    
    read version.  better be 6
    some sort of other version.  better be 2.
    "sample count"
    8BIM + samp
    brush bitmap data for each brush
    then brush settings?
    
    */
    
    FMPSDStream *stream = [FMPSDStream PSDStreamForReadingURL:url];
    
    
    if (![stream hasLengthToRead:4]) { // makes sure there's actually a minimum amount of data in this file.
        
        NSLog(@"Empty ABR file");
        if (err) {
            *err = [NSError errorWithDomain:@"8BPS" code:1 userInfo:@{NSLocalizedDescriptionKey: @"Empty ABR file"}];
        }
        
        return NO;
    }
    
    
    
    _version = [stream readInt16];
    FMPSDDebug(@"Version %d", _version);
    
    if (_version < 6) {
        NSLog(@"FMABR Doesn't support brush versions less than 6");
        if (err) {
            *err = [NSError errorWithDomain:@"8BPS" code:1 userInfo:@{NSLocalizedDescriptionKey: @"ABR format is too old"}];
        }
        return NO;
    }
    
    // This is from the documentation.  It's rubbish
    _numberOfBrushes = [stream readInt16];
    FMPSDDebug(@"Lame version of brushes in file %d", _numberOfBrushes);
    
    _versionVersion = _numberOfBrushes; // it's a version of the version.
    
    uint32_t sig;
    FMPSDCheckSig('8BIM', sig, stream, err);
    FMPSDCheckSig('samp', sig, stream, err);
    
    // skip through all the data to find the number of brushes.
    _numberOfBrushes = 0;
    uint32_t length = [stream readInt32];
    long currentPosition = [stream location];
    
    long endPosition = currentPosition + length;
    
    FMPSDDebug(@"Finding brush count");
    
    while ([stream hasLengthToRead:0] && [stream location] < endPosition) {
        uint32_t brushSize = [stream readInt32];
        
        // pad it to a multiple of 4
        brushSize = (brushSize + (3)) & ~0x03;
        
        [stream skipLength:brushSize];
        _numberOfBrushes++;
    }
    
    FMPSDDebug(@"%d brushes in ABR file", _numberOfBrushes);
    
    [stream seekToLocation:currentPosition];
    
    for (uint16_t idx = 0; idx < _numberOfBrushes; idx++) {
        
        FMPSDDebug(@"Attempting to load brush %d at location %ld", idx, [stream location]);
        
        if (![self loadBrushInStream:stream error:err]) {
            FMPSDDebug(@"Problem loading brush %d", idx);
            return NO;
        }
        
    }
    
    FMPSDDebug(@"Location after brush bitmap data: %ld", [stream location]);
    
    FMPSDCheckSig('8BIM', sig, stream, err);
    FMPSDCheckSig('patt', sig, stream, err);
    
    uint32_t patternInfoLength = [stream readInt32];
    [stream skipLength:patternInfoLength];
    
    FMPSDCheckSig('8BIM', sig, stream, err);
    FMPSDCheckSig('desc', sig, stream, err);
    
    // The desc section is a length, a descriptor version (16), and then a descriptor: a unicode class name, a class ID,
    // an item count, and then the items. The first item should be the 'Brsh' list.
    // This used to just skip 30 bytes, which only worked when the class name was one character, and the class ID and key were four character IDs.
    uint32_t descLength  = [stream readInt32];
    uint32_t descVersion = [stream readInt32];
    
    NSString *className = [stream readPSDString16];
    
    uint32_t classID = 0;
    NSString *classIDString = [stream readPSDStringOrGetFourByteID:&classID];
    
    uint32_t itemCount = [stream readInt32];
    
    FMPSDDebug(@"desc length: %d version: %d class: '%@' id: '%@' / '%@' items: %d", descLength, descVersion, className, classIDString, FMPSDStringForHFSTypeCode(classID), itemCount);
    
    uint32_t keyID = 0;
    NSString *keyString = [stream readPSDStringOrGetFourByteID:&keyID];
    
    if (!((keyID == 'Brsh') || [keyString isEqualToString:@"Brsh"])) {
        
        NSString *s = [NSString stringWithFormat:@"Expected 'Brsh' in ABR desc section, found '%@'", keyString ? keyString : FMPSDStringForHFSTypeCode(keyID)];
        NSLog(@"%@", s);
        if (err) {
            *err = FMABRError(s);
        }
        
        return NO;
    }
    
    FMPSDCheckSig('VlLs', sig, stream, err);
    
    int32_t brushInfoSectionCount = [stream readSInt32];
    
    // Each entry starts with at least a four byte 'Objc' signature, so a count that's negative or more than the rest of the file could hold is bogus.
    if ((brushInfoSectionCount < 0) || ![stream hasLengthToRead:(NSUInteger)brushInfoSectionCount * 4]) {
        
        NSString *s = [NSString stringWithFormat:@"Invalid brush settings count in ABR file: %d", brushInfoSectionCount];
        NSLog(@"%@", s);
        if (err) {
            *err = FMABRError(s);
        }
        
        return NO;
    }
    
    for (int32_t i = 0; i < brushInfoSectionCount; i++) {
        
        FMPSDCheckSig('Objc', sig, stream, err);
        
        FMPSDDescriptor *d = [FMPSDDescriptor descriptorWithStream:stream psd:nil];
        
        debug(@"d: '%@'", d);
        
        FMPSDDescriptor *brsh = [[d attributes] objectForKey:@"Brsh"];
        FMPSDDescriptor *scatterDynamics = [[d attributes] objectForKey:@"scatterDynamics"];
        
        NSString *brushSampleDataID = [[brsh attributes] objectForKey:@"sampledData"];
        
        FMPSBrush *brush = [self brushWithId:brushSampleDataID];
        if (!brush) {
            brush = [FMPSBrush new];
            [brush setComputed:YES];
            [[self brushes] addObject:brush];
        }
        
        [brush setDescriptor:d];
        
        if (brsh) {
            [brush setName:[[brsh attributes] objectForKey:@"Nm  "]];
            
            [brush setAngle:[[[brsh attributes] objectForKey:@"Angl"] doubleValue]];
            [brush setDiameter:[[[brsh attributes] objectForKey:@"Dmtr"] doubleValue]];
            [brush setSpacing:[[[brsh attributes] objectForKey:@"Spcn"] doubleValue]];
            [brush setHardness:[[[brsh attributes] objectForKey:@"Hrdn"] doubleValue]];
            [brush setRoundness:[[[brsh attributes] objectForKey:@"Rndn"] doubleValue]];
        }
        
        if (scatterDynamics) {
            
            if ([[scatterDynamics attributes] objectForKey:@"jitter"]) {
                [brush setScatterJitter:[[[scatterDynamics attributes] objectForKey:@"jitter"] doubleValue]];
            }
            
        }
        
        
        
        if ([[d attributes] objectForKey:@"Nm  "]) {
            [brush setName:[[d attributes] objectForKey:@"Nm  "]];
        }
    }
    
    
    return YES;
}

- (BOOL)loadBrushInStream:(FMPSDStream*)stream error:(NSError *__autoreleasing *)err {
    
    FMPSBrush *brush = [FMPSBrush new];
    
    uint32_t sectionLength = [stream readInt32];
    
    sectionLength = (sectionLength + (3)) & ~0x03;
    
    long brushEndLocation = [stream location] + sectionLength;
    
    uint8_t stringLength = [stream readInt8];
    
    // Photoshop's brush IDs are always 36 characters, but we read the length from the file and skip relative to it, so other lengths are fine.
    if (stringLength != 36) {
        FMPSDDebug(@"Unexpected brush ID length: %d", stringLength);
    }
    
    NSString *idString = [stream readPSDStringOfLength:stringLength];
    
    FMPSDDebug(@"idString: %@", idString);
    
    [brush setSampledDataID:idString];
    
    if (_versionVersion == 1) { // Still a sampled brush, there's just a shorter (10 byte) header before the bounds.
        FMPSDDebug(@"reading v6.1 sampled brush");
        
        // The ABR docs say these 10 bytes are elliptical brush settings (misc, spacing, diameter, roundness, angle, hardness),
        // but in v6.1 files they aren't. Nobody knows what they are, so skip them. GIMP does the same.
        
        [stream skipLength:10];
    }
    else if (_versionVersion == 2) { // 2 = Sampled brush
        
        long endLocation = [stream location] + 264;
        
        [stream seekToLocation:endLocation];
    }
    else {
        debug(@"uknown bursh type: %d", _versionVersion);
    }
    
    int32_t t = [stream readSInt32];
    int32_t l = [stream readSInt32];
    int32_t b = [stream readSInt32];
    int32_t r = [stream readSInt32];
    uint16_t depth = [stream readInt16];
    uint8_t compressionType  = [stream readInt8];
    
    FMPSDDebug(@"%d %d %d %d, depth: %d, comp: %d", t, l, b, r, depth, compressionType);
    
    if ((depth != 8) && (depth != 16)) {
        
        NSString *s = [NSString stringWithFormat:@"Unsupported brush depth in ABR file: %d", depth];
        NSLog(@"%@", s);
        if (err) {
            *err = [NSError errorWithDomain:@"8BPS" code:1 userInfo:@{NSLocalizedDescriptionKey: s}];
        }
        
        return NO;
    }
    
    if ((compressionType != 0) && (compressionType != 1)) { // 0 = raw, 1 = RLE
        
        NSString *s = [NSString stringWithFormat:@"Unsupported brush compression type in ABR file: %d", compressionType];
        NSLog(@"%@", s);
        if (err) {
            *err = [NSError errorWithDomain:@"8BPS" code:1 userInfo:@{NSLocalizedDescriptionKey: s}];
        }
        
        return NO;
    }
    
    // Do the math in 64 bits so that crazy bounds can't overflow, and make sure we've got a sane size before allocating anything.
    int64_t signedWidth  = (int64_t)r - (int64_t)l;
    int64_t signedHeight = (int64_t)b - (int64_t)t;
    
    if ((signedWidth <= 0) || (signedHeight <= 0) || (signedWidth > FMABRMaxBrushDimension) || (signedHeight > FMABRMaxBrushDimension)) {
        
        NSString *s = [NSString stringWithFormat:@"Invalid brush bounds in ABR file: %d %d %d %d", t, l, b, r];
        NSLog(@"%@", s);
        if (err) {
            *err = [NSError errorWithDomain:@"8BPS" code:1 userInfo:@{NSLocalizedDescriptionKey: s}];
        }
        
        return NO;
    }
    
    size_t width  = (size_t)signedWidth;
    size_t height = (size_t)signedHeight;
    
    // 16 bit brushes are stored as big endian samples. We read them as bytes here, and then convert them to 8 bit below.
    size_t bytesPerPixel    = depth / 8;
    size_t rowBytes         = width * bytesPerPixel;
    size_t bitmapDataLength = rowBytes * height;
    
    NSMutableData *bitmap = nil;
    
    if (!compressionType) {
        bitmap = [stream readDataOfLength:bitmapDataLength];
    }
    else {
        // better be rle.
        
        uint16_t *lineLengths  = [[NSMutableData dataWithLength:sizeof(uint16_t) * height] mutableBytes];
        
        for (size_t i = 0; i < height; i++) {
            lineLengths[i] = [stream readInt16];
        }
        
        
        bitmap = [NSMutableData dataWithLength:sizeof(char) * bitmapDataLength];
        char *buffer = [bitmap mutableBytes];
        char *source = [[NSMutableData dataWithLength:sizeof(char) * (rowBytes * 2)] mutableBytes];
        
        size_t pos = 0;
        int lineIndex = 0;
        for (uint32_t i = 0; i < height; i++) {
            uint16_t len = lineLengths[lineIndex++];
            
            // This used to be an FMAssert, which goes away in release builds- and then we'd read past the end of source.
            if (len > (rowBytes * 2)) {
                
                NSString *s = [NSString stringWithFormat:@"Invalid RLE line length in ABR file: %d (row bytes %zu)", len, rowBytes];
                NSLog(@"%@", s);
                if (err) {
                    *err = [NSError errorWithDomain:@"8BPS" code:1 userInfo:@{NSLocalizedDescriptionKey: s}];
                }
                
                return NO;
            }
            
            [stream readChars:(char*)source maxLength:len];
            
            if (!FMABRDecodeRLELine(source, len, buffer + pos, rowBytes)) {
                
                NSString *s = [NSString stringWithFormat:@"Invalid RLE data in ABR file for line %u", i];
                NSLog(@"%@", s);
                if (err) {
                    *err = [NSError errorWithDomain:@"8BPS" code:1 userInfo:@{NSLocalizedDescriptionKey: s}];
                }
                
                return NO;
            }
            
            pos += rowBytes;
        }
    }
    
    if (bitmap && (depth == 16)) {
        
        // The rest of the brush code (and Acorn) wants 8 bit grayscale, so scale each big endian 16 bit sample down to 8 bits.
        size_t pixelCount = width * height;
        NSMutableData *eightBitBitmap = [NSMutableData dataWithLength:pixelCount];
        uint8_t *dst = [eightBitBitmap mutableBytes];
        const uint8_t *src = [bitmap bytes];
        
        for (size_t i = 0; i < pixelCount; i++) {
            uint32_t value = ((uint32_t)src[i * 2] << 8) | src[(i * 2) + 1];
            dst[i] = (uint8_t)(((value * 255) + 32767) / 65535);
        }
        
        bitmap = eightBitBitmap;
    }
    
    if (bitmap) {
        
        CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceGenericGray);
        
        CGContextRef ctx = CGBitmapContextCreate([bitmap mutableBytes], width, height, 8, width, cs, (CGBitmapInfo)kCGImageAlphaNone);
        
        if (!ctx) {
            NSLog(@"%s:%d", __FUNCTION__, __LINE__);
            if (err) {
                *err = FMABRError([NSString stringWithFormat:@"Could not create a %zu x %zu bitmap for an ABR brush", width, height]);
            }
            CGColorSpaceRelease(cs);
            return NO;
        }
        
        CGImageRef img = CGBitmapContextCreateImage(ctx);
        
        if (!img) {
            NSLog(@"%s:%d", __FUNCTION__, __LINE__);
            if (err) {
                *err = FMABRError([NSString stringWithFormat:@"Could not create a %zu x %zu image for an ABR brush", width, height]);
            }
            CGColorSpaceRelease(cs);
            CGContextRelease(ctx);
            return NO;
        }
        
        [brush setImage:img];
        
        CGImageRelease(img);
        
        // FIXME: set the real x,y here.
        [brush setBounds:CGRectMake(0, 0, width, height)];
        
        
        [[self brushes] addObject:brush];
        
        CGColorSpaceRelease(cs);
        CGContextRelease(ctx);
    }
    
    [stream seekToLocation:brushEndLocation];
    
    return YES;
    
}

@end


@implementation FMPSBrush

- (void)dealloc {
    
    if (_image) {
        CGImageRelease(_image);
    }
    
}

- (void)setImage:(CGImageRef)newImage {
    
    
    if (_image != newImage) {
    
        if (_image) {
            CGImageRelease(_image);
        }
        
        if (newImage) {
            CGImageRetain(newImage);
        }
        
        _image = newImage;
    }
}

- (CGImageRef)image {
    return _image;
}


- (NSString*)description {
    NSString *f = [super description];
    
    f = [f stringByAppendingFormat:@" %@ %@ diameter: %f angle: %f spacing: %f hardness: %f roundness: %f", _name, _computed ? @"computed" : @"sampled", _diameter, _angle, _spacing, _hardness, _roundness];
    
    return f;
}

@end
