//
//  FMPSDVectorShape.m
//  fmpsd
//
//  Created by August Mueller on 12/1/26.
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//

#import "FMPSDVectorShape.h"
#import "FMPSD.h"
#import "FMPSDDescriptor.h"
#import "FMPSDGradient.h"
#import "FMPSDStream.h"
#import "FMPSDUtils.h"

// These live in FMPSDGradient.m.
@interface FMPSDGradient (FMPSDVectorShapePrivate)
- (void)loadDescriptor:(FMPSDDescriptor*)grad;
+ (void)getSRGB:(CGFloat*)rgb fromColorDescriptor:(FMPSDDescriptor*)colorDesc;
@end

static CGColorRef FMPSDVectorShapeCreateColor(FMPSDDescriptor *colorDesc, CGFloat alpha) {

    if (![colorDesc isKindOfClass:[FMPSDDescriptor class]]) {
        return NULL;
    }

    CGFloat rgb[3] = { 0.0, 0.0, 0.0 };
    [FMPSDGradient getSRGB:rgb fromColorDescriptor:colorDesc];

    CGFloat components[] = { rgb[0], rgb[1], rgb[2], alpha };
    CGColorSpaceRef srgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGColorRef color = CGColorCreate(srgb, components);
    CGColorSpaceRelease(srgb);

    return color;
}

static NSString *FMPSDVectorShapeTrimmedString(id value) {

    if (![value isKindOfClass:[NSString class]]) {
        return nil;
    }

    return [value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
}

static double FMPSDVectorShapeDouble(NSDictionary *atts, NSString *key, double defaultValue) {

    id v = [atts objectForKey:key];

    if ([v isKindOfClass:[NSNumber class]]) {
        return [v doubleValue];
    }

    return defaultValue;
}

static void FMPSDVectorShapeAddSubpathToPath(FMPSDVectorSubpath *subpath, CGMutablePathRef path) {

    NSArray *knots = [subpath knots];
    NSUInteger count = [knots count];

    if (!count) {
        return;
    }

    FMPSDVectorKnot *first = [knots firstObject];
    CGPathMoveToPoint(path, NULL, [first anchor].x, [first anchor].y);

    NSUInteger segmentCount = [subpath closed] ? count : count - 1;

    for (NSUInteger i = 0; i < segmentCount; i++) {

        FMPSDVectorKnot *from = [knots objectAtIndex:i];
        FMPSDVectorKnot *to   = [knots objectAtIndex:(i + 1) % count];

        BOOL isLine = CGPointEqualToPoint([from controlOut], [from anchor]) && CGPointEqualToPoint([to controlIn], [to anchor]);

        if (isLine) {

            // The closing line is added by CGPathCloseSubpath.
            if (![subpath closed] || i + 1 < count) {
                CGPathAddLineToPoint(path, NULL, [to anchor].x, [to anchor].y);
            }
        }
        else {
            CGPathAddCurveToPoint(path, NULL, [from controlOut].x, [from controlOut].y, [to controlIn].x, [to controlIn].y, [to anchor].x, [to anchor].y);
        }
    }

    if ([subpath closed]) {
        CGPathCloseSubpath(path);
    }
}


@implementation FMPSDVectorKnot

- (NSString *)description {
    return [NSString stringWithFormat:@"%@ in:%@ anchor:%@ out:%@ linked:%d", [super description], NSStringFromPoint(NSPointFromCGPoint(_controlIn)), NSStringFromPoint(NSPointFromCGPoint(_anchor)), NSStringFromPoint(NSPointFromCGPoint(_controlOut)), _linked];
}

@end


@implementation FMPSDVectorSubpath {
    CGPathRef _path;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _operation = FMPSDVectorShapeOperationDefault;
        _knots = @[];
    }
    return self;
}

- (void)dealloc {
    CGPathRelease(_path);
}

- (CGPathRef)CGPath {

    if (!_path) {
        CGMutablePathRef p = CGPathCreateMutable();
        FMPSDVectorShapeAddSubpathToPath(self, p);
        _path = p;
    }

    return _path;
}

- (NSString *)description {
    return [NSString stringWithFormat:@"%@ closed:%d operation:%ld knots:%@", [super description], _closed, (long)_operation, _knots];
}

@end


@implementation FMPSDVectorShapeOrigin

- (instancetype)init {
    self = [super init];
    if (self) {
        _transform = CGAffineTransformIdentity;
    }
    return self;
}

- (NSString *)description {
    return [NSString stringWithFormat:@"%@ type:%ld index:%ld bounds:%@ invalidated:%d", [super description], (long)_type, (long)_index, NSStringFromRect(NSRectFromCGRect(_bounds)), _invalidated];
}

@end


@implementation FMPSDVectorShape {
    CGPathRef _path;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _subpaths            = @[];
        _origins             = @[];
        _strokeDashes        = @[];
        _fillEnabled         = YES;
        _strokeOpacity       = 1.0;
        _strokeMiterLimit    = 100.0;
        _strokeAlignment     = FMPSDVectorShapeStrokeAlignmentInside;
        _fillGradientScale   = 1.0;
        _fillGradientAngle   = 0.0;
        _fillGradientAlignedWithLayer = YES;
    }
    return self;
}

- (void)dealloc {
    CGPathRelease(_path);
    CGColorRelease(_fillColor);
    CGColorRelease(_strokeColor);
}

- (void)setFillColor:(CGColorRef)fillColor {
    if (fillColor != _fillColor) {
        CGColorRelease(_fillColor);
        _fillColor = CGColorRetain(fillColor);
    }
}

- (void)setStrokeColor:(CGColorRef)strokeColor {
    if (strokeColor != _strokeColor) {
        CGColorRelease(_strokeColor);
        _strokeColor = CGColorRetain(strokeColor);
    }
}

- (BOOL)hasPath {
    return [_subpaths count] > 0;
}

- (BOOL)hasFill {
    return _fillType != FMPSDVectorShapeFillTypeNone;
}

- (CGPathRef)CGPath {

    if (!_path) {
        CGMutablePathRef p = CGPathCreateMutable();
        for (FMPSDVectorSubpath *subpath in _subpaths) {
            FMPSDVectorShapeAddSubpathToPath(subpath, p);
        }
        _path = p;
    }

    return _path;
}

- (BOOL)hasSimpleOperations {

    if ([_subpaths count] < 2) {
        return YES;
    }

    for (FMPSDVectorSubpath *subpath in _subpaths) {
        if ([subpath operation] != FMPSDVectorShapeOperationCombine && [subpath operation] != FMPSDVectorShapeOperationDefault) {
            return NO;
        }
    }

    return YES;
}

- (nullable FMPSDVectorShapeOrigin *)simpleOrigin {

    if ([_subpaths count] != 1 || [_origins count] != 1) {
        return nil;
    }

    FMPSDVectorShapeOrigin *origin = [_origins firstObject];

    if ([origin invalidated] || !CGAffineTransformIsIdentity([origin transform])) {
        return nil;
    }

    if (CGRectIsEmpty([origin bounds])) {
        return nil;
    }

    FMPSDVectorShapeOriginType type = [origin type];

    if (type == FMPSDVectorShapeOriginTypeRectangle || type == FMPSDVectorShapeOriginTypeRoundedRectangle || type == FMPSDVectorShapeOriginTypeEllipse) {
        return origin;
    }

    return nil;
}

#pragma mark Reading

- (BOOL)readPathFromStream:(FMPSDStream*)stream length:(uint32_t)length psd:(FMPSD*)psd {

    // https://www.adobe.com/devnet-apps/photoshop/fileformatashtml/#50577409_17587

    if (length < 8) {
        return NO;
    }

    uint32_t version = [stream readInt32];
    if (version != 3) {
        NSLog(@"FMPSDVectorShape: unknown vector mask version %d", version);
        [stream skipLength:length - 4];
        return NO;
    }

    uint32_t flags = [stream readInt32];
    _maskInverted   = (flags & 1) != 0;
    _maskNotLinked  = (flags & 2) != 0;
    _maskDisabled   = (flags & 4) != 0;

    CGFloat width  = [psd width];
    CGFloat height = [psd height];

    NSMutableArray *subpaths = [NSMutableArray array];
    NSMutableArray *knots = nil;
    NSInteger knotsLeft = 0;

    uint32_t recordCount = (length - 8) / 26;

    for (uint32_t i = 0; i < recordCount; i++) {

        long recordStart = [stream location];
        uint16_t selector = [stream readInt16];

        if (selector == 0 || selector == 3) {
            // Subpath length record: knot count, then (in CS6 and later) the boolean operation for this subpath.
            uint16_t knotCount = [stream readInt16];
            int16_t operation  = (int16_t)[stream readInt16];

            FMPSDVectorSubpath *subpath = [FMPSDVectorSubpath new];
            [subpath setClosed:selector == 0];

            if (operation >= FMPSDVectorShapeOperationExclude && operation <= FMPSDVectorShapeOperationIntersect) {
                [subpath setOperation:operation];
            }
            else {
                [subpath setOperation:FMPSDVectorShapeOperationDefault];
            }

            knots = [NSMutableArray arrayWithCapacity:knotCount];
            [subpath setKnots:knots];
            [subpaths addObject:subpath];
            knotsLeft = knotCount;
        }
        else if (selector == 1 || selector == 2 || selector == 4 || selector == 5) {

            // Three points (control in, anchor, control out), each stored as vertical then horizontal,
            // as signed 8.24 fixed point fractions of the canvas size, from the top left.
            CGPoint points[3];
            for (int p = 0; p < 3; p++) {
                double v = (int32_t)[stream readInt32] / 16777216.0;
                double h = (int32_t)[stream readInt32] / 16777216.0;
                // Round off the fixed point noise, so 14.9999976 comes back as 15.
                CGFloat x = round(h * width * 1000.0) / 1000.0;
                CGFloat y = round((height - (v * height)) * 1000.0) / 1000.0;
                points[p] = CGPointMake(x, y);
            }

            if (knots && knotsLeft > 0) {
                FMPSDVectorKnot *knot = [FMPSDVectorKnot new];
                [knot setControlIn:points[0]];
                [knot setAnchor:points[1]];
                [knot setControlOut:points[2]];
                [knot setLinked:selector == 1 || selector == 4];
                [knots addObject:knot];
                knotsLeft--;
            }
            else {
                debug(@"FMPSDVectorShape: knot record without a subpath");
            }
        }
        else if (selector == 8) {
            // Initial fill rule record. 1 means the mask starts out with all pixels.
            _startsWithAllPixels = [stream readInt16] == 1;
        }

        // 6 is the path fill rule record, which is always empty. 7 is the clipboard record, which we don't need.

        [stream seekToLocation:recordStart + 26];
    }

    // Each subpath is a fixed copy from here on.
    for (FMPSDVectorSubpath *subpath in subpaths) {
        [subpath setKnots:[[subpath knots] copy]];
    }

    [self setSubpaths:subpaths];

    CGPathRelease(_path);
    _path = NULL;

    return YES;
}

- (void)loadFillDescriptor:(FMPSDDescriptor*)descriptor key:(uint32_t)key {

    [self setFillDescriptor:descriptor];

    NSDictionary *atts = [descriptor attributes];

    if (key == 'SoCo') {
        [self setFillType:FMPSDVectorShapeFillTypeSolidColor];

        CGColorRef c = FMPSDVectorShapeCreateColor([atts objectForKey:@"Clr "], 1.0);
        [self setFillColor:c];
        CGColorRelease(c);
    }
    else if (key == 'GdFl') {
        [self setFillType:FMPSDVectorShapeFillTypeGradient];

        FMPSDDescriptor *grad = [atts objectForKey:@"Grad"];
        if ([grad isKindOfClass:[FMPSDDescriptor class]]) {
            FMPSDGradient *gradient = [FMPSDGradient new];
            [gradient loadDescriptor:grad];
            [self setFillGradient:gradient];
        }

        NSString *type = FMPSDVectorShapeTrimmedString([atts objectForKey:@"Type"]);
        if ([type isEqualToString:@"Rdl"]) {
            [self setFillGradientType:FMPSDVectorShapeGradientTypeRadial];
        }
        else if ([type isEqualToString:@"Angl"]) {
            [self setFillGradientType:FMPSDVectorShapeGradientTypeAngle];
        }
        else if ([type isEqualToString:@"Rflc"]) {
            [self setFillGradientType:FMPSDVectorShapeGradientTypeReflected];
        }
        else if ([type isEqualToString:@"Dmnd"]) {
            [self setFillGradientType:FMPSDVectorShapeGradientTypeDiamond];
        }
        else {
            [self setFillGradientType:FMPSDVectorShapeGradientTypeLinear];
        }

        [self setFillGradientAngle:FMPSDVectorShapeDouble(atts, @"Angl", 0.0)]; // Photoshop leaves Angl out when it's 0.
        [self setFillGradientScale:FMPSDVectorShapeDouble(atts, @"Scl ", 100.0) / 100.0];
        [self setFillGradientReversed:[[atts objectForKey:@"Rvrs"] boolValue]];

        if ([atts objectForKey:@"Algn"]) {
            [self setFillGradientAlignedWithLayer:[[atts objectForKey:@"Algn"] boolValue]];
        }

        FMPSDDescriptor *offset = [atts objectForKey:@"Ofst"];
        if ([offset isKindOfClass:[FMPSDDescriptor class]]) {
            // Percentages, and Photoshop's vertical goes down.
            CGFloat x = FMPSDVectorShapeDouble([offset attributes], @"Hrzn", 0.0) / 100.0;
            CGFloat y = FMPSDVectorShapeDouble([offset attributes], @"Vrtc", 0.0) / 100.0;
            [self setFillGradientOffset:CGPointMake(x, -y)];
        }
    }
    else if (key == 'PtFl') {
        [self setFillType:FMPSDVectorShapeFillTypePattern];
    }
    else {
        NSLog(@"FMPSDVectorShape: unknown fill type '%@'", FMPSDStringForHFSTypeCode(key));
    }
}

- (void)loadStrokeDescriptor:(FMPSDDescriptor*)descriptor {

    [self setStrokeDescriptor:descriptor];

    NSDictionary *atts = [descriptor attributes];

    if ([atts objectForKey:@"strokeEnabled"]) {
        [self setStrokeEnabled:[[atts objectForKey:@"strokeEnabled"] boolValue]];
    }

    if ([atts objectForKey:@"fillEnabled"]) {
        [self setFillEnabled:[[atts objectForKey:@"fillEnabled"] boolValue]];
    }

    CGFloat resolution = FMPSDVectorShapeDouble(atts, @"strokeStyleResolution", 72.0);
    if (resolution <= 0) {
        resolution = 72.0;
    }

    CGFloat width = FMPSDVectorShapeDouble(atts, @"strokeStyleLineWidth", 1.0);

    // The width is usually in points, which Photoshop converts to pixels using the resolution.
    if ([[[descriptor units] objectForKey:@"strokeStyleLineWidth"] unsignedIntValue] == '#Pnt') {
        width = width * resolution / 72.0;
    }

    [self setStrokeWidth:width];
    [self setStrokeOpacity:MIN(MAX(FMPSDVectorShapeDouble(atts, @"strokeStyleOpacity", 100.0) / 100.0, 0.0), 1.0)];
    [self setStrokeMiterLimit:FMPSDVectorShapeDouble(atts, @"strokeStyleMiterLimit", 100.0)];

    NSString *alignment = [atts objectForKey:@"strokeStyleLineAlignment"];
    if ([alignment isEqualToString:@"strokeStyleAlignCenter"]) {
        [self setStrokeAlignment:FMPSDVectorShapeStrokeAlignmentCenter];
    }
    else if ([alignment isEqualToString:@"strokeStyleAlignOutside"]) {
        [self setStrokeAlignment:FMPSDVectorShapeStrokeAlignmentOutside];
    }
    else {
        [self setStrokeAlignment:FMPSDVectorShapeStrokeAlignmentInside];
    }

    NSString *cap = [atts objectForKey:@"strokeStyleLineCapType"];
    if ([cap isEqualToString:@"strokeStyleRoundCap"]) {
        [self setStrokeLineCap:FMPSDVectorShapeLineCapRound];
    }
    else if ([cap isEqualToString:@"strokeStyleSquareCap"]) {
        [self setStrokeLineCap:FMPSDVectorShapeLineCapSquare];
    }
    else {
        [self setStrokeLineCap:FMPSDVectorShapeLineCapButt];
    }

    NSString *join = [atts objectForKey:@"strokeStyleLineJoinType"];
    if ([join isEqualToString:@"strokeStyleRoundJoin"]) {
        [self setStrokeLineJoin:FMPSDVectorShapeLineJoinRound];
    }
    else if ([join isEqualToString:@"strokeStyleBevelJoin"]) {
        [self setStrokeLineJoin:FMPSDVectorShapeLineJoinBevel];
    }
    else {
        [self setStrokeLineJoin:FMPSDVectorShapeLineJoinMiter];
    }

    // Dashes are stored as multiples of the line width.
    NSMutableArray *dashes = [NSMutableArray array];
    for (id d in [atts objectForKey:@"strokeStyleLineDashSet"]) {
        if ([d isKindOfClass:[NSNumber class]]) {
            [dashes addObject:@([d doubleValue] * width)];
        }
    }
    [self setStrokeDashes:dashes];

    FMPSDDescriptor *content = [atts objectForKey:@"strokeStyleContent"];
    if ([content isKindOfClass:[FMPSDDescriptor class]]) {
        CGColorRef c = FMPSDVectorShapeCreateColor([[content attributes] objectForKey:@"Clr "], 1.0);
        [self setStrokeColor:c];
        CGColorRelease(c);
    }
}

- (void)loadOriginationDescriptor:(FMPSDDescriptor*)descriptor psd:(FMPSD*)psd {

    CGFloat height = [psd height];

    NSMutableArray *origins = [NSMutableArray array];

    for (FMPSDDescriptor *d in [[descriptor attributes] objectForKey:@"keyDescriptorList"]) {

        if (![d isKindOfClass:[FMPSDDescriptor class]]) {
            continue;
        }

        NSDictionary *atts = [d attributes];

        FMPSDVectorShapeOrigin *origin = [FMPSDVectorShapeOrigin new];
        [origin setDescriptor:d];
        [origin setType:(FMPSDVectorShapeOriginType)[[atts objectForKey:@"keyOriginType"] integerValue]];
        [origin setIndex:[[atts objectForKey:@"keyOriginIndex"] integerValue]];
        [origin setInvalidated:[[atts objectForKey:@"keyShapeInvalidated"] boolValue]];

        FMPSDDescriptor *bbox = [atts objectForKey:@"keyOriginShapeBBox"];
        if ([bbox isKindOfClass:[FMPSDDescriptor class]]) {
            NSDictionary *b = [bbox attributes];
            CGFloat top    = FMPSDVectorShapeDouble(b, @"Top ", 0.0);
            CGFloat left   = FMPSDVectorShapeDouble(b, @"Left", 0.0);
            CGFloat bottom = FMPSDVectorShapeDouble(b, @"Btom", 0.0);
            CGFloat right  = FMPSDVectorShapeDouble(b, @"Rght", 0.0);
            [origin setBounds:CGRectMake(left, height - bottom, right - left, bottom - top)];
        }

        FMPSDDescriptor *trnf = [atts objectForKey:@"Trnf"];
        if ([trnf isKindOfClass:[FMPSDDescriptor class]]) {
            NSDictionary *t = [trnf attributes];
            CGAffineTransform transform;
            transform.a  = FMPSDVectorShapeDouble(t, @"xx", 1.0);
            transform.b  = FMPSDVectorShapeDouble(t, @"xy", 0.0);
            transform.c  = FMPSDVectorShapeDouble(t, @"yx", 0.0);
            transform.d  = FMPSDVectorShapeDouble(t, @"yy", 1.0);
            transform.tx = FMPSDVectorShapeDouble(t, @"tx", 0.0);
            transform.ty = FMPSDVectorShapeDouble(t, @"ty", 0.0);
            [origin setTransform:transform];
        }

        FMPSDDescriptor *radii = [atts objectForKey:@"keyOriginRRectRadii"];
        if ([radii isKindOfClass:[FMPSDDescriptor class]]) {
            NSDictionary *r = [radii attributes];
            [origin setTopLeftRadius:FMPSDVectorShapeDouble(r, @"topLeft", 0.0)];
            [origin setTopRightRadius:FMPSDVectorShapeDouble(r, @"topRight", 0.0)];
            [origin setBottomRightRadius:FMPSDVectorShapeDouble(r, @"bottomRight", 0.0)];
            [origin setBottomLeftRadius:FMPSDVectorShapeDouble(r, @"bottomLeft", 0.0)];
        }

        [origins addObject:origin];
    }

    [self setOrigins:origins];
}

- (NSString *)description {
    return [NSString stringWithFormat:@"%@ fillType:%ld fillEnabled:%d strokeEnabled:%d strokeWidth:%f subpaths:%@ origins:%@", [super description], (long)_fillType, _fillEnabled, _strokeEnabled, _strokeWidth, _subpaths, _origins];
}

@end
