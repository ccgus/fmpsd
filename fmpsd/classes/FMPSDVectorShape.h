//
//  FMPSDVectorShape.h
//  fmpsd
//
//  Created by August Mueller on 12/1/26.
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//
//  The vector parts of a Photoshop shape layer. A shape layer is a fill layer ('vscg', or 'SoCo'/'GdFl'/'PtFl' in
//  older files) clipped by a vector mask ('vsms', or 'vmsk' in older files). Newer files also have a stroke ('vstk')
//  and the original "live" shape the path was made from ('vogk').
//
//  All points and rects here are in pixels, in canvas coordinates with the origin in the bottom left, the same as
//  -[FMPSDLayer frame].

#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

NS_ASSUME_NONNULL_BEGIN

@class FMPSD;
@class FMPSDDescriptor;
@class FMPSDGradient;
@class FMPSDStream;

// How a subpath combines with the subpaths before it.
typedef NS_ENUM(NSInteger, FMPSDVectorShapeOperation) {
    FMPSDVectorShapeOperationDefault   = -1, // Older files don't say. Photoshop combines these.
    FMPSDVectorShapeOperationExclude   = 0,  // Exclude overlapping shapes (xor).
    FMPSDVectorShapeOperationCombine   = 1,  // Combine shapes (union).
    FMPSDVectorShapeOperationSubtract  = 2,  // Subtract front shape.
    FMPSDVectorShapeOperationIntersect = 3,  // Intersect shape areas.
};

typedef NS_ENUM(NSInteger, FMPSDVectorShapeFillType) {
    FMPSDVectorShapeFillTypeNone = 0,
    FMPSDVectorShapeFillTypeSolidColor, // 'SoCo'
    FMPSDVectorShapeFillTypeGradient,   // 'GdFl'
    FMPSDVectorShapeFillTypePattern,    // 'PtFl', we don't read the pattern itself.
};

typedef NS_ENUM(NSInteger, FMPSDVectorShapeGradientType) {
    FMPSDVectorShapeGradientTypeLinear = 0, // 'Lnr '
    FMPSDVectorShapeGradientTypeRadial,     // 'Rdl '
    FMPSDVectorShapeGradientTypeAngle,      // 'Angl'
    FMPSDVectorShapeGradientTypeReflected,  // 'Rflc'
    FMPSDVectorShapeGradientTypeDiamond,    // 'Dmnd'
};

typedef NS_ENUM(NSInteger, FMPSDVectorShapeStrokeAlignment) {
    FMPSDVectorShapeStrokeAlignmentInside = 0,
    FMPSDVectorShapeStrokeAlignmentCenter,
    FMPSDVectorShapeStrokeAlignmentOutside,
};

typedef NS_ENUM(NSInteger, FMPSDVectorShapeLineCap) {
    FMPSDVectorShapeLineCapButt = 0,
    FMPSDVectorShapeLineCapRound,
    FMPSDVectorShapeLineCapSquare,
};

typedef NS_ENUM(NSInteger, FMPSDVectorShapeLineJoin) {
    FMPSDVectorShapeLineJoinMiter = 0,
    FMPSDVectorShapeLineJoinRound,
    FMPSDVectorShapeLineJoinBevel,
};

// Values of keyOriginType in the 'vogk' descriptor.
typedef NS_ENUM(NSInteger, FMPSDVectorShapeOriginType) {
    FMPSDVectorShapeOriginTypeUnknown          = 0,
    FMPSDVectorShapeOriginTypeRectangle        = 1,
    FMPSDVectorShapeOriginTypeRoundedRectangle = 2,
    FMPSDVectorShapeOriginTypeLine             = 4,
    FMPSDVectorShapeOriginTypeEllipse          = 5,
};


@interface FMPSDVectorKnot : NSObject

@property (assign) CGPoint controlIn;  // The control point for the curve coming into the anchor.
@property (assign) CGPoint anchor;
@property (assign) CGPoint controlOut; // The control point for the curve leaving the anchor.
@property (assign) BOOL linked;        // Photoshop keeps the two control points in a line.

@end


@interface FMPSDVectorSubpath : NSObject

@property (assign) BOOL closed;
@property (assign) FMPSDVectorShapeOperation operation;
@property (strong) NSArray<FMPSDVectorKnot*> *knots;

// A path made from the knots, with cubic curves between every pair of anchors.
- (CGPathRef)CGPath CF_RETURNS_NOT_RETAINED;

@end


// The live shape a path was made from. Photoshop keeps one of these for each subpath drawn with a shape tool.
@interface FMPSDVectorShapeOrigin : NSObject

@property (assign) FMPSDVectorShapeOriginType type;
@property (assign) NSInteger index;          // keyOriginIndex, which subpath this is for.
@property (assign) CGRect bounds;            // keyOriginShapeBBox
@property (assign) CGAffineTransform transform; // Trnf
@property (assign) BOOL invalidated;         // keyShapeInvalidated, the path was edited, so this isn't a live shape anymore.

// keyOriginRRectRadii, only for rounded rectangles.
@property (assign) CGFloat topLeftRadius;
@property (assign) CGFloat topRightRadius;
@property (assign) CGFloat bottomRightRadius;
@property (assign) CGFloat bottomLeftRadius;

@property (strong, nullable) FMPSDDescriptor *descriptor;

@end


@interface FMPSDVectorShape : NSObject

// From the vector mask.
@property (strong) NSArray<FMPSDVectorSubpath*> *subpaths;
@property (assign) BOOL maskInverted;
@property (assign) BOOL maskNotLinked;
@property (assign) BOOL maskDisabled;
@property (assign) BOOL startsWithAllPixels; // The initial fill rule record says the mask starts out filled.

// The subpaths combined into one path. Only correct when -hasSimpleOperations is YES, otherwise you'll need to
// combine the subpaths yourself with boolean operations.
- (CGPathRef)CGPath CF_RETURNS_NOT_RETAINED;

// YES if there's only one subpath, or every subpath is combined (not subtracted, intersected or excluded).
- (BOOL)hasSimpleOperations;

// Fill
@property (assign) FMPSDVectorShapeFillType fillType;
@property (strong, nullable) FMPSDDescriptor *fillDescriptor;
@property (nonatomic, nullable) CGColorRef fillColor; // sRGB, for solid fills.

@property (strong, nullable) FMPSDGradient *fillGradient;
@property (assign) FMPSDVectorShapeGradientType fillGradientType;
@property (assign) CGFloat fillGradientAngle;  // Degrees, counter clockwise from pointing right.
@property (assign) CGFloat fillGradientScale;  // 1.0 is 100%.
@property (assign) BOOL fillGradientReversed;
@property (assign) BOOL fillGradientAlignedWithLayer;
@property (assign) CGPoint fillGradientOffset; // A fraction of the shape's (or canvas's) size, y is up.

// Stroke. If there's no 'vstk' block, the fill is on and the stroke is off.
@property (strong, nullable) FMPSDDescriptor *strokeDescriptor;
@property (assign) BOOL fillEnabled;
@property (assign) BOOL strokeEnabled;
@property (nonatomic, nullable) CGColorRef strokeColor; // sRGB. nil if the stroke isn't a solid color.
@property (assign) CGFloat strokeWidth;        // Pixels.
@property (assign) CGFloat strokeOpacity;      // 0..1
@property (assign) CGFloat strokeMiterLimit;     // The raw strokeStyleMiterLimit value from the file.
@property (assign) FMPSDVectorShapeStrokeAlignment strokeAlignment;
@property (assign) FMPSDVectorShapeLineCap strokeLineCap;
@property (assign) FMPSDVectorShapeLineJoin strokeLineJoin;
@property (strong) NSArray<NSNumber*> *strokeDashes; // Dash, gap, dash, gap… in pixels. Empty for a solid line.

// Live shapes ('vogk').
@property (strong) NSArray<FMPSDVectorShapeOrigin*> *origins;

// Returns the live shape origin if this shape is exactly one live rectangle, rounded rectangle or ellipse that
// hasn't been rotated or edited.
- (nullable FMPSDVectorShapeOrigin *)simpleOrigin;

// These are called by FMPSDLayer while reading.
- (BOOL)readPathFromStream:(FMPSDStream*)stream length:(uint32_t)length psd:(FMPSD*)psd;
- (void)loadFillDescriptor:(FMPSDDescriptor*)descriptor key:(uint32_t)key;
- (void)loadStrokeDescriptor:(FMPSDDescriptor*)descriptor;
- (void)loadOriginationDescriptor:(FMPSDDescriptor*)descriptor psd:(FMPSD*)psd;

- (BOOL)hasPath;
- (BOOL)hasFill;

@end

NS_ASSUME_NONNULL_END
