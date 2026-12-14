//
//  FMPSDDescriptor.h
//  fmpsd
//
//  Created by August Mueller on 10/27/10.
//  Copyright 2010 Flying Meat Inc. All rights reserved.
//

#import <Foundation/Foundation.h>
#import "FMPSDStream.h"

@class FMPSD;
@interface FMPSDDescriptor : NSObject {
    
}

@property (weak) FMPSD *psd;
@property (strong) NSMutableDictionary *attributes;

// The unit type ('#Pxl', '#Pnt', '#Prc', etc) of each unit float ('UntF') attribute, as an NSNumber, keyed the same as attributes.
@property (strong) NSMutableDictionary *units;

@property (strong) NSString *name;
@property (assign) uint32_t classId;
@property (strong) NSString *classIdString;

@property (assign) uint32_t itemCount;

@property (strong) NSMutableArray *items;

+ (id)descriptorWithStream:(FMPSDStream*)stream psd:(FMPSD*)psd;

// Converts a color component for the document's encoding (32 bit documents store linear values).
// Without a document the component is returned unchanged.
- (CGFloat)encodedColorComponent:(CGFloat)component;

// The points of the contour (a 'ShpC' descriptor, as layer effects use) in the attribute key, in order. Each is a
// dictionary with "x" and "y" (0–255) and "corner" (a BOOL, YES where the curve has a corner rather than going smoothly
// through the point). A straight line from (0, 0) to (255, 255) when there's no contour.
- (NSArray<NSDictionary *> *)contourPointsForKey:(NSString *)key;

@end
