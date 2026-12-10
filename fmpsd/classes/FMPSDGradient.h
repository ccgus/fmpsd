//
//  FMPSDGradient.h
//  fmpsd
//
//  Created by August Mueller on 11/11/26.
//  Copyright 2026 Flying Meat Inc. All rights reserved.
//
//  Reads Photoshop gradient (.grd) files (version 5, which is what Photoshop 6 and later write).
//
//  Photoshop stores color stops and opacity stops separately, each with a "midpoint" between
//  neighboring stops. -getFlattenedColors:locations: merges all of that into a single list of
//  sRGB colors (with alpha) and locations (0..1)

#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

NS_ASSUME_NONNULL_BEGIN

@class FMPSDDescriptor;

typedef NS_ENUM(NSInteger, FMPSDGradientForm) {
    FMPSDGradientFormCustomStops = 0, // 'CstS', a regular solid gradient.
    FMPSDGradientFormNoise,           // 'ClNs', a noise gradient. These have no stops we can use.
};

typedef NS_ENUM(NSInteger, FMPSDGradientColorStopType) {
    FMPSDGradientColorStopTypeUser = 0,   // 'UsrS', the stop has its own color.
    FMPSDGradientColorStopTypeForeground, // 'FrgC', use the current foreground color.
    FMPSDGradientColorStopTypeBackground, // 'BckC', use the current background color.
};


@interface FMPSDGradientColorStop : NSObject

@property (assign) FMPSDGradientColorStopType type;

// sRGB components, 0..1. Colors stored as HSB, CMYK, Lab, or gray are converted when read.
@property (assign) CGFloat red;
@property (assign) CGFloat green;
@property (assign) CGFloat blue;

@property (assign) CGFloat location; // 0..1
@property (assign) CGFloat midpoint; // 0..1, position of the 50% blend between the previous stop and this one.

// An opaque sRGB color made from red/green/blue.
@property (readonly) CGColorRef color;

@end


@interface FMPSDGradientOpacityStop : NSObject

@property (assign) CGFloat opacity;  // 0..1
@property (assign) CGFloat location; // 0..1
@property (assign) CGFloat midpoint; // 0..1, position of the 50% blend between the previous stop and this one.

@end


@interface FMPSDGradient : NSObject

@property (strong) NSString *name;
@property (assign) FMPSDGradientForm form;
@property (assign) CGFloat smoothness; // 0..1, Photoshop's "Smoothness" slider. Not used when flattening.

// Sorted by location.
@property (strong) NSArray<FMPSDGradientColorStop*> *colorStops;
@property (strong) NSArray<FMPSDGradientOpacityStop*> *opacityStops;

// The raw 'Grad' descriptor, in case you want to poke at something we don't parse.
@property (strong, nullable) FMPSDDescriptor *descriptor;

// Used for foreground/background color stops when flattening. Default to black and white, like Photoshop.
// Set these to the app's current foreground/background colors if you have them.
@property (nonatomic, nullable) CGColorRef foregroundColor;
@property (nonatomic, nullable) CGColorRef backgroundColor;

// Returns an array of FMPSDGradient objects, or nil if the file can't be read.
+ (nullable NSArray<FMPSDGradient*>*)gradientsWithContentsOfURL:(NSURL*)fileURL error:(NSError *__autoreleasing *)err;
+ (nullable NSArray<FMPSDGradient*>*)gradientsWithData:(NSData*)data error:(NSError *__autoreleasing *)err;

// Merges the color and opacity stops (and their midpoints) into one list of stops that can be
// drawn with plain linear interpolation. colors are sRGB CGColorRefs with alpha, locations are
// NSNumbers from 0..1. Two stops can share a location, which makes a hard edge.
// Returns NO (and empty arrays) for noise gradients.
- (BOOL)getFlattenedColors:(NSArray * _Nullable __autoreleasing * _Nullable)outColors locations:(NSArray<NSNumber*> * _Nullable __autoreleasing * _Nullable)outLocations;

// Reads a Photoshop color descriptor ('RGBC', 'HSBC', 'CMYC', 'Grsc', 'LbCl') into sRGB components, 0..1.
// Unsupported colors (such as book colors) come back black.
+ (void)getSRGB:(CGFloat*)rgb fromColorDescriptor:(FMPSDDescriptor*)colorDesc;

@end

NS_ASSUME_NONNULL_END
