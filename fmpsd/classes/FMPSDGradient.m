//
//  FMPSDGradient.m
//  fmpsd
//
//  Created by August Mueller on 11/11/26.
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import "FMPSDGradient.h"
#import "FMPSD.h"
#import "FMPSDStream.h"
#import "FMPSDDescriptor.h"
#import "FMPSDUtils.h"

extern BOOL FMPSDPrintDebugInfo;

// Photoshop stores stop locations as 0..4096, and midpoints as a percentage.
#define FMPSDGradientLocationScale 4096.0

static CGColorSpaceRef FMPSDGradientSRGBColorSpace(void) {
    static CGColorSpaceRef cs = NULL;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    });
    return cs;
}

static NSError *FMPSDGradientError(NSString *message) {
    return [NSError errorWithDomain:@"8BGR" code:1 userInfo:@{NSLocalizedDescriptionKey: message}];
}

#pragma mark - Stops

@implementation FMPSDGradientColorStop

- (instancetype)init {
    self = [super init];
    if (self) {
        _midpoint = 0.5;
    }
    return self;
}

- (CGColorRef)color {
    
    CGFloat components[] = { _red, _green, _blue, 1.0 };
    CGColorRef color = CGColorCreate(FMPSDGradientSRGBColorSpace(), components);
    
    return (__bridge CGColorRef)CFBridgingRelease(color);
}

- (NSString *)description {
    return [NSString stringWithFormat:@"<%@ %p type: %ld rgb: %.3f %.3f %.3f loc: %.3f mid: %.2f>", [self class], (__bridge void *)self, (long)_type, _red, _green, _blue, _location, _midpoint];
}

@end

@implementation FMPSDGradientOpacityStop

- (instancetype)init {
    self = [super init];
    if (self) {
        _opacity  = 1.0;
        _midpoint = 0.5;
    }
    return self;
}

- (NSString *)description {
    return [NSString stringWithFormat:@"<%@ %p opacity: %.3f loc: %.3f mid: %.2f>", [self class], (__bridge void *)self, _opacity, _location, _midpoint];
}

@end

#pragma mark - Flattening helpers

typedef struct {
    CGFloat location;
    CGFloat midpoint;
    CGFloat values[3];
} FMPSDGradientPoint;

// Photoshop's midpoint: the spot between two stops where the colors are blended 50/50.
// Interpolation on either side of it is linear.
static CGFloat FMPSDGradientApplyMidpoint(CGFloat u, CGFloat midpoint) {
    
    midpoint = MIN(MAX(midpoint, 0.01), 0.99);
    
    if (u <= midpoint) {
        return 0.5 * (u / midpoint);
    }
    
    return 0.5 + 0.5 * ((u - midpoint) / (1.0 - midpoint));
}

// Evaluates sorted points at location t. When several points share a location (a hard edge), rightSide
// picks the value just after t, otherwise the value just before it.
static void FMPSDGradientEvaluate(FMPSDGradientPoint *points, NSUInteger count, NSUInteger valueCount, CGFloat t, BOOL rightSide, CGFloat *outValues) {
    
    FMAssert(count > 0);
    
    FMPSDGradientPoint *found = NULL;
    NSUInteger upperIndex = 0;
    
    if (rightSide) {
        
        // The last point at or before t.
        NSInteger lowerIndex = -1;
        for (NSUInteger i = 0; i < count; i++) {
            if (points[i].location <= t) {
                lowerIndex = (NSInteger)i;
            }
        }
        
        if (lowerIndex < 0) {
            found = &points[0];
        }
        else if ((NSUInteger)lowerIndex == count - 1 || fabs(points[lowerIndex].location - t) < 0.000000001) {
            found = &points[lowerIndex];
        }
        else {
            upperIndex = (NSUInteger)lowerIndex + 1;
        }
    }
    else {
        
        // The first point at or after t.
        NSInteger foundUpper = -1;
        for (NSUInteger i = 0; i < count; i++) {
            if (points[i].location >= t) {
                foundUpper = (NSInteger)i;
                break;
            }
        }
        
        if (foundUpper < 0) {
            found = &points[count - 1];
        }
        else if (foundUpper == 0 || fabs(points[foundUpper].location - t) < 0.000000001) {
            found = &points[foundUpper];
        }
        else {
            upperIndex = (NSUInteger)foundUpper;
        }
    }
    
    if (found) {
        for (NSUInteger v = 0; v < valueCount; v++) {
            outValues[v] = found->values[v];
        }
        return;
    }
    
    FMPSDGradientPoint *a = &points[upperIndex - 1];
    FMPSDGradientPoint *b = &points[upperIndex];
    
    CGFloat u = (t - a->location) / (b->location - a->location);
    CGFloat f = FMPSDGradientApplyMidpoint(u, b->midpoint);
    
    for (NSUInteger v = 0; v < valueCount; v++) {
        outValues[v] = a->values[v] + (b->values[v] - a->values[v]) * f;
    }
}

static void FMPSDGradientAddMidpointLocations(FMPSDGradientPoint *points, NSUInteger count, NSMutableArray<NSNumber*> *locations) {
    
    for (NSUInteger i = 1; i < count; i++) {
        
        FMPSDGradientPoint *a = &points[i - 1];
        FMPSDGradientPoint *b = &points[i];
        
        if (b->location > a->location && fabs(b->midpoint - 0.5) > 0.001) {
            CGFloat m = MIN(MAX(b->midpoint, 0.01), 0.99);
            [locations addObject:@(a->location + (b->location - a->location) * m)];
        }
    }
}

#pragma mark - FMPSDGradient

@implementation FMPSDGradient {
    CGColorRef _foregroundColor;
    CGColorRef _backgroundColor;
}

+ (nullable NSArray<FMPSDGradient*>*)gradientsWithContentsOfURL:(NSURL*)fileURL error:(NSError *__autoreleasing *)err {
    
    NSData *data = [NSData dataWithContentsOfURL:fileURL options:0 error:err];
    if (!data) {
        return nil;
    }
    
    return [self gradientsWithData:data error:err];
}

+ (nullable NSArray<FMPSDGradient*>*)gradientsWithData:(NSData*)data error:(NSError *__autoreleasing *)err {
    
    // defaults write com.flyingmeat.Acorn8 FMPSDDebug 1
    FMPSDPrintDebugInfo = FMPSDPrintDebugInfo || [[NSUserDefaults standardUserDefaults] boolForKey:@"FMPSDDebug"];
    
    NSMutableArray *gradients = [NSMutableArray array];
    
    @try {
        if (![self readGradientsFromStream:[FMPSDStream PSDStreamForReadingData:data] intoArray:gradients error:err]) {
            debug(@"%s:%d Not a valid GRD, returning nil.", __FUNCTION__, __LINE__);
            return nil;
        }
    }
    @catch (NSException *exception) {
        NSLog(@"%@", exception);
        if (err) {
            *err = FMPSDGradientError([exception reason] ? [exception reason] : @"Could not read gradient file");
        }
        return nil;
    }
    
    return gradients;
}

+ (BOOL)readGradientsFromStream:(FMPSDStream*)stream intoArray:(NSMutableArray*)gradients error:(NSError *__autoreleasing *)err {
    
    if (![stream hasLengthToRead:10]) {
        if (err) {
            *err = FMPSDGradientError(@"Empty GRD file");
        }
        return NO;
    }
    
    uint32_t sig;
    FMPSDCheckSig('8BGR', sig, stream, err);
    
    uint16_t version = [stream readInt16];
    FMPSDDebug(@"GRD version %d", version);
    
    if (version != 5) {
        // Version 3 is the pre-Photoshop 6 binary format, which isn't descriptor based.
        NSLog(@"FMPSDGradient doesn't support gradient file version %d", version);
        if (err) {
            *err = FMPSDGradientError([NSString stringWithFormat:@"Unsupported GRD version %d", version]);
        }
        return NO;
    }
    
    uint32_t descriptorVersion = [stream readInt32];
    if (descriptorVersion != 16) {
        NSLog(@"FMPSDGradient unexpected descriptor version %d", descriptorVersion);
        if (err) {
            *err = FMPSDGradientError(@"Unexpected GRD descriptor version");
        }
        return NO;
    }
    
    FMPSDDescriptor *root = [FMPSDDescriptor descriptorWithStream:stream psd:nil];
    if (!root) {
        if (err) {
            *err = FMPSDGradientError(@"Could not read GRD descriptor");
        }
        return NO;
    }
    
    NSArray *list = [[root attributes] objectForKey:@"GrdL"];
    if (![list isKindOfClass:[NSArray class]]) {
        if (err) {
            *err = FMPSDGradientError(@"GRD file has no gradient list");
        }
        return NO;
    }
    
    for (FMPSDDescriptor *item in list) {
        
        if (![item isKindOfClass:[FMPSDDescriptor class]]) {
            continue;
        }
        
        FMPSDDescriptor *grad = [[item attributes] objectForKey:@"Grad"];
        if (![grad isKindOfClass:[FMPSDDescriptor class]]) {
            // Just in case the list holds the gradients directly.
            grad = item;
        }
        
        FMPSDGradient *gradient = [[self alloc] init];
        [gradient loadDescriptor:grad];
        [gradients addObject:gradient];
        
        FMPSDDebug(@"Gradient '%@' with %ld color stops, %ld opacity stops", [gradient name], [[gradient colorStops] count], [[gradient opacityStops] count]);
    }
    
    return YES;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _colorStops   = @[];
        _opacityStops = @[];
        
        CGFloat black[] = { 0.0, 0.0, 0.0, 1.0 };
        CGFloat white[] = { 1.0, 1.0, 1.0, 1.0 };
        _foregroundColor = CGColorCreate(FMPSDGradientSRGBColorSpace(), black);
        _backgroundColor = CGColorCreate(FMPSDGradientSRGBColorSpace(), white);
    }
    return self;
}

- (void)dealloc {
    CGColorRelease(_foregroundColor);
    CGColorRelease(_backgroundColor);
}

- (CGColorRef)foregroundColor {
    return _foregroundColor;
}

- (void)setForegroundColor:(CGColorRef)foregroundColor {
    if (_foregroundColor != foregroundColor) {
        CGColorRetain(foregroundColor);
        CGColorRelease(_foregroundColor);
        _foregroundColor = foregroundColor;
    }
}

- (CGColorRef)backgroundColor {
    return _backgroundColor;
}

- (void)setBackgroundColor:(CGColorRef)backgroundColor {
    if (_backgroundColor != backgroundColor) {
        CGColorRetain(backgroundColor);
        CGColorRelease(_backgroundColor);
        _backgroundColor = backgroundColor;
    }
}

- (NSString *)description {
    return [NSString stringWithFormat:@"<%@ %p '%@' form: %ld smoothness: %.2f\ncolorStops: %@\nopacityStops: %@>", [self class], (__bridge void *)self, _name, (long)_form, _smoothness, _colorStops, _opacityStops];
}

#pragma mark - Reading

+ (NSString*)cleanedName:(NSString*)name {
    
    // Photoshop's built in gradients have names like "$$$/DefaultGradient/ForegroundToBackground=Foreground to Background"
    if ([name hasPrefix:@"$$$/"]) {
        NSRange r = [name rangeOfString:@"="];
        if (r.location != NSNotFound) {
            return [name substringFromIndex:NSMaxRange(r)];
        }
    }
    
    return name;
}

+ (CGFloat)locationFromAttributes:(NSDictionary*)atts {
    CGFloat loc = [[atts objectForKey:@"Lctn"] doubleValue] / FMPSDGradientLocationScale;
    return MIN(MAX(loc, 0.0), 1.0);
}

+ (CGFloat)midpointFromAttributes:(NSDictionary*)atts {
    
    if (![atts objectForKey:@"Mdpn"]) {
        return 0.5;
    }
    
    return [[atts objectForKey:@"Mdpn"] doubleValue] / 100.0;
}

- (void)loadDescriptor:(FMPSDDescriptor*)grad {
    
    [self setDescriptor:grad];
    
    NSDictionary *atts = [grad attributes];
    
    NSString *name = [atts objectForKey:@"Nm  "];
    [self setName:name ? [[self class] cleanedName:name] : @""];
    
    NSString *form = [atts objectForKey:@"GrdF"];
    [self setForm:[form isEqualToString:@"ClNs"] ? FMPSDGradientFormNoise : FMPSDGradientFormCustomStops];
    
    if ([atts objectForKey:@"Intr"]) {
        [self setSmoothness:[[atts objectForKey:@"Intr"] doubleValue] / FMPSDGradientLocationScale];
    }
    
    NSMutableArray *colorStops = [NSMutableArray array];
    for (FMPSDDescriptor *d in [atts objectForKey:@"Clrs"]) {
        
        if (![d isKindOfClass:[FMPSDDescriptor class]]) {
            continue;
        }
        
        NSDictionary *stopAtts = [d attributes];
        
        FMPSDGradientColorStop *stop = [FMPSDGradientColorStop new];
        [stop setLocation:[[self class] locationFromAttributes:stopAtts]];
        [stop setMidpoint:[[self class] midpointFromAttributes:stopAtts]];
        
        NSString *type = [stopAtts objectForKey:@"Type"];
        if ([type isEqualToString:@"FrgC"]) {
            [stop setType:FMPSDGradientColorStopTypeForeground];
        }
        else if ([type isEqualToString:@"BckC"]) {
            [stop setType:FMPSDGradientColorStopTypeBackground];
        }
        else {
            [stop setType:FMPSDGradientColorStopTypeUser];
        }
        
        FMPSDDescriptor *colorDesc = [stopAtts objectForKey:@"Clr "];
        if ([colorDesc isKindOfClass:[FMPSDDescriptor class]]) {
            CGFloat rgb[3] = { 0.0, 0.0, 0.0 };
            [[self class] getSRGB:rgb fromColorDescriptor:colorDesc];
            [stop setRed:rgb[0]];
            [stop setGreen:rgb[1]];
            [stop setBlue:rgb[2]];
        }
        
        [colorStops addObject:stop];
    }
    
    NSMutableArray *opacityStops = [NSMutableArray array];
    for (FMPSDDescriptor *d in [atts objectForKey:@"Trns"]) {
        
        if (![d isKindOfClass:[FMPSDDescriptor class]]) {
            continue;
        }
        
        NSDictionary *stopAtts = [d attributes];
        
        FMPSDGradientOpacityStop *stop = [FMPSDGradientOpacityStop new];
        [stop setLocation:[[self class] locationFromAttributes:stopAtts]];
        [stop setMidpoint:[[self class] midpointFromAttributes:stopAtts]];
        
        if ([stopAtts objectForKey:@"Opct"]) {
            CGFloat opacity = [[stopAtts objectForKey:@"Opct"] doubleValue] / 100.0;
            [stop setOpacity:MIN(MAX(opacity, 0.0), 1.0)];
        }
        
        [opacityStops addObject:stop];
    }
    
    NSComparator byLocation = ^NSComparisonResult(id a, id b) {
        CGFloat la = [[a valueForKey:@"location"] doubleValue];
        CGFloat lb = [[b valueForKey:@"location"] doubleValue];
        if (la < lb) {
            return NSOrderedAscending;
        }
        if (la > lb) {
            return NSOrderedDescending;
        }
        return NSOrderedSame;
    };
    
    // Stable, so stops sharing a location keep their file order (that's how hard edges are made).
    [self setColorStops:[colorStops sortedArrayWithOptions:NSSortStable usingComparator:byLocation]];
    [self setOpacityStops:[opacityStops sortedArrayWithOptions:NSSortStable usingComparator:byLocation]];
}

+ (void)getSRGB:(CGFloat*)rgb fromColorDescriptor:(FMPSDDescriptor*)colorDesc {
    
    NSDictionary *c = [colorDesc attributes];
    NSString *classId = FMPSDStringForHFSTypeCode([colorDesc classId]);
    
    if ([c objectForKey:@"redFloat"]) { // Newer versions of Photoshop can write 0..1 floats.
        rgb[0] = [[colorDesc psd] encodedColorComponent:[[c objectForKey:@"redFloat"] doubleValue]];
        rgb[1] = [[colorDesc psd] encodedColorComponent:[[c objectForKey:@"greenFloat"] doubleValue]];
        rgb[2] = [[colorDesc psd] encodedColorComponent:[[c objectForKey:@"blueFloat"] doubleValue]];
    }
    else if ([c objectForKey:@"Rd  "]) { // 'RGBC'
        rgb[0] = [[colorDesc psd] encodedColorComponent:[[c objectForKey:@"Rd  "] doubleValue] / 255.0];
        rgb[1] = [[colorDesc psd] encodedColorComponent:[[c objectForKey:@"Grn "] doubleValue] / 255.0];
        rgb[2] = [[colorDesc psd] encodedColorComponent:[[c objectForKey:@"Bl  "] doubleValue] / 255.0];
    }
    else if ([c objectForKey:@"H   "]) { // 'HSBC', hue in degrees, saturation and brightness in percent.
        CGFloat h = fmod([[c objectForKey:@"H   "] doubleValue], 360.0);
        if (h < 0) {
            h += 360.0;
        }
        CGFloat s = [[c objectForKey:@"Strt"] doubleValue] / 100.0;
        CGFloat v = [[c objectForKey:@"Brgh"] doubleValue] / 100.0;
        
        CGFloat hh = h / 60.0;
        NSInteger i = (NSInteger)floor(hh) % 6;
        CGFloat f = hh - floor(hh);
        CGFloat p = v * (1.0 - s);
        CGFloat q = v * (1.0 - s * f);
        CGFloat t = v * (1.0 - s * (1.0 - f));
        
        switch (i) {
            case 0: rgb[0] = v; rgb[1] = t; rgb[2] = p; break;
            case 1: rgb[0] = q; rgb[1] = v; rgb[2] = p; break;
            case 2: rgb[0] = p; rgb[1] = v; rgb[2] = t; break;
            case 3: rgb[0] = p; rgb[1] = q; rgb[2] = v; break;
            case 4: rgb[0] = t; rgb[1] = p; rgb[2] = v; break;
            default: rgb[0] = v; rgb[1] = p; rgb[2] = q; break;
        }
        
        for (int j = 0; j < 3; j++) {
            rgb[j] = [[colorDesc psd] encodedColorComponent:rgb[j]];
        }
    }
    else if ([c objectForKey:@"Gry "]) { // 'Grsc', percent of ink, so 100 is black.
        CGFloat g = 1.0 - ([[c objectForKey:@"Gry "] doubleValue] / 100.0);
        rgb[0] = g;
        rgb[1] = g;
        rgb[2] = g;
    }
    else if ([c objectForKey:@"Cyn "]) { // 'CMYC', percentages.
    
        CGFloat comps[] = { [[c objectForKey:@"Cyn "] doubleValue] / 100.0,
                            [[c objectForKey:@"Mgnt"] doubleValue] / 100.0,
                            [[c objectForKey:@"Ylw "] doubleValue] / 100.0,
                            [[c objectForKey:@"Blck"] doubleValue] / 100.0,
                            1.0 };
                            
        CGColorSpaceRef cmyk = CGColorSpaceCreateWithName(kCGColorSpaceGenericCMYK);
        [self getSRGB:rgb fromComponents:comps inColorSpace:cmyk];
        CGColorSpaceRelease(cmyk);
    }
    else if ([c objectForKey:@"Lmnc"]) { // 'LbCl'
    
        CGFloat whitePoint[] = { 0.9642, 1.0, 0.8249 }; // D50
        CGFloat range[]      = { -128.0, 127.0, -128.0, 127.0 };
        CGFloat comps[]      = { [[c objectForKey:@"Lmnc"] doubleValue],
                                 [[c objectForKey:@"A   "] doubleValue],
                                 [[c objectForKey:@"B   "] doubleValue],
                                 1.0 };
                                 
        CGColorSpaceRef lab = CGColorSpaceCreateLab(whitePoint, NULL, range);
        [self getSRGB:rgb fromComponents:comps inColorSpace:lab];
        CGColorSpaceRelease(lab);
    }
    else {
        // Book colors ('BkCl') only reference a swatch book, so we have nothing to go on.
        NSLog(@"FMPSDGradient: unsupported color type '%@', using black. %@", classId, c);
        rgb[0] = 0.0;
        rgb[1] = 0.0;
        rgb[2] = 0.0;
    }
    
    for (int i = 0; i < 3; i++) {
        rgb[i] = MIN(MAX(rgb[i], 0.0), 1.0);
    }
}

+ (void)getSRGB:(CGFloat*)rgb fromComponents:(CGFloat*)comps inColorSpace:(CGColorSpaceRef)cs {
    
    if (!cs) {
        return;
    }
    
    CGColorRef source    = CGColorCreate(cs, comps);
    CGColorRef converted = source ? CGColorCreateCopyByMatchingToColorSpace(FMPSDGradientSRGBColorSpace(), kCGRenderingIntentDefault, source, NULL) : NULL;
    
    if (converted && CGColorGetNumberOfComponents(converted) >= 3) {
        const CGFloat *c = CGColorGetComponents(converted);
        rgb[0] = c[0];
        rgb[1] = c[1];
        rgb[2] = c[2];
    }
    
    CGColorRelease(converted);
    CGColorRelease(source);
}

#pragma mark - Flattening

- (void)getSRGB:(CGFloat*)rgb forColorStop:(FMPSDGradientColorStop*)stop {
    
    CGColorRef color = NULL;
    if ([stop type] == FMPSDGradientColorStopTypeForeground) {
        color = _foregroundColor;
    }
    else if ([stop type] == FMPSDGradientColorStopTypeBackground) {
        color = _backgroundColor;
    }
    
    if (color) {
        
        CGColorRef converted = CGColorCreateCopyByMatchingToColorSpace(FMPSDGradientSRGBColorSpace(), kCGRenderingIntentDefault, color, NULL);
        if (converted && CGColorGetNumberOfComponents(converted) >= 3) {
            const CGFloat *c = CGColorGetComponents(converted);
            rgb[0] = c[0];
            rgb[1] = c[1];
            rgb[2] = c[2];
            CGColorRelease(converted);
            return;
        }
        
        CGColorRelease(converted);
    }
    
    rgb[0] = [stop red];
    rgb[1] = [stop green];
    rgb[2] = [stop blue];
}

- (BOOL)getFlattenedColors:(NSArray * _Nullable __autoreleasing * _Nullable)outColors locations:(NSArray<NSNumber*> * _Nullable __autoreleasing * _Nullable)outLocations {
    
    NSMutableArray *colors    = [NSMutableArray array];
    NSMutableArray *locations = [NSMutableArray array];
    
    if (outColors) {
        *outColors = colors;
    }
    
    if (outLocations) {
        *outLocations = locations;
    }
    
    if (_form == FMPSDGradientFormNoise) {
        return NO;
    }
    
    // Fill in plain C arrays so evaluating is quick and simple. If a gradient somehow has no stops, use
    // Photoshop's defaults: black to white, fully opaque.
    NSUInteger colorCount = MAX([_colorStops count], (NSUInteger)1);
    NSUInteger alphaCount = MAX([_opacityStops count], (NSUInteger)1);
    
    NSMutableData *colorData = [NSMutableData dataWithLength:sizeof(FMPSDGradientPoint) * MAX(colorCount, (NSUInteger)2)];
    NSMutableData *alphaData = [NSMutableData dataWithLength:sizeof(FMPSDGradientPoint) * alphaCount];
    FMPSDGradientPoint *colorPoints = [colorData mutableBytes];
    FMPSDGradientPoint *alphaPoints = [alphaData mutableBytes];
    
    if ([_colorStops count]) {
        for (NSUInteger i = 0; i < colorCount; i++) {
            FMPSDGradientColorStop *stop = [_colorStops objectAtIndex:i];
            colorPoints[i].location = [stop location];
            colorPoints[i].midpoint = [stop midpoint];
            [self getSRGB:colorPoints[i].values forColorStop:stop];
        }
    }
    else {
        colorCount = 2;
        colorPoints[0] = (FMPSDGradientPoint){ 0.0, 0.5, { 0.0, 0.0, 0.0 } };
        colorPoints[1] = (FMPSDGradientPoint){ 1.0, 0.5, { 1.0, 1.0, 1.0 } };
    }
    
    if ([_opacityStops count]) {
        for (NSUInteger i = 0; i < alphaCount; i++) {
            FMPSDGradientOpacityStop *stop = [_opacityStops objectAtIndex:i];
            alphaPoints[i].location  = [stop location];
            alphaPoints[i].midpoint  = [stop midpoint];
            alphaPoints[i].values[0] = [stop opacity];
        }
    }
    else {
        alphaPoints[0] = (FMPSDGradientPoint){ 0.0, 0.5, { 1.0, 0.0, 0.0 } };
    }
    
    // Every spot where either curve bends gets a stop. Between those, both color and opacity are linear,
    // so a plain linear gradient reproduces Photoshop's exactly (ignoring smoothness).
    NSMutableArray<NSNumber*> *breaks = [NSMutableArray arrayWithObjects:@(0.0), @(1.0), nil];
    
    for (NSUInteger i = 0; i < colorCount; i++) {
        [breaks addObject:@(colorPoints[i].location)];
    }
    
    for (NSUInteger i = 0; i < alphaCount; i++) {
        [breaks addObject:@(alphaPoints[i].location)];
    }
    
    FMPSDGradientAddMidpointLocations(colorPoints, colorCount, breaks);
    FMPSDGradientAddMidpointLocations(alphaPoints, alphaCount, breaks);
    
    [breaks sortUsingSelector:@selector(compare:)];
    
    CGFloat lastLocation = -1.0;
    for (NSNumber *n in breaks) {
        
        CGFloat t = [n doubleValue];
        if (fabs(t - lastLocation) < 0.000001) {
            continue;
        }
        lastLocation = t;
        
        CGFloat leftColor[3], rightColor[3], leftAlpha[1], rightAlpha[1];
        FMPSDGradientEvaluate(colorPoints, colorCount, 3, t, NO,  leftColor);
        FMPSDGradientEvaluate(colorPoints, colorCount, 3, t, YES, rightColor);
        FMPSDGradientEvaluate(alphaPoints, alphaCount, 1, t, NO,  leftAlpha);
        FMPSDGradientEvaluate(alphaPoints, alphaCount, 1, t, YES, rightAlpha);
        
        CGFloat left[]  = { leftColor[0],  leftColor[1],  leftColor[2],  leftAlpha[0] };
        CGFloat right[] = { rightColor[0], rightColor[1], rightColor[2], rightAlpha[0] };
        
        CGColorRef c = CGColorCreate(FMPSDGradientSRGBColorSpace(), left);
        [colors addObject:CFBridgingRelease(c)];
        [locations addObject:@(t)];
        
        BOOL hardEdge = NO;
        for (int i = 0; i < 4; i++) {
            if (fabs(left[i] - right[i]) > 0.000001) {
                hardEdge = YES;
            }
        }
        
        if (hardEdge) {
            c = CGColorCreate(FMPSDGradientSRGBColorSpace(), right);
            [colors addObject:CFBridgingRelease(c)];
            [locations addObject:@(t)];
        }
    }
    
    return YES;
}

@end
