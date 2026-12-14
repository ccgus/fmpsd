//
//  FMPSDDescriptor.m
//  fmpsd
//
//  Created by August Mueller on 10/27/10.
//  Copyright 2010 Flying Meat Inc. All rights reserved.
//

#import "FMPSDDescriptor.h"
#import "FMPSD.h"
#import "FMPSDTextEngineParser.h"
#import "FMPSDUtils.h"

@interface FMPSDDescriptor()
- (BOOL)readStream:(FMPSDStream*)stream;
@end

@implementation FMPSDDescriptor

+ (id)descriptorWithStream:(FMPSDStream*)stream psd:(FMPSD*)psd {
    
    FMPSDDescriptor *ret = [[self alloc] init];
    
    [ret setPsd:psd];
    
    if (![ret readStream:stream]) {
        return 0x00;
    }
    
    return ret;
}

- (id)init {
    self = [super init];
    if (self != nil) {
        _attributes = [NSMutableDictionary dictionary];
        _units = [NSMutableDictionary dictionary];
    }
    return self;
}

- (void)readEnumFromStream:(FMPSDStream*)stream {
    
    /*
     
     00008ce0  00 00 00 0c 74 65 78 74  47 72 69 64 64 69 6e 67  |....textGridding|
     00008cf0  65 6e 75 6d 00 00 00 0c  74 65 78 74 47 72 69 64  |enum....textGrid| classIDString
     00008d00  64 69 6e 67 00 00 00 00  4e 6f 6e 65 00 00 00 00  |ding....None....| ClassID (None) | TypeID Length (0)
     00008d10  4f 72 6e 74 65 6e 75 6d  00 00 00 00 4f 72 6e 74  |Orntenum....Ornt| TypeID (Ornt)
     00008d20  00 00 00 00 48 72 7a 6e  00 00 00 00 41 6e 74 41  |....Hrzn....AntA|
     00008d30  65 6e 75 6d 00 00 00 00  41 6e 6e 74 00 00 00 0e  |enum....Annt....|
     00008d40  61 6e 74 69 41 6c 69 61  73 53 68 61 72 70 00 00  |antiAliasSharp..|
     
     Variable Unicode string: name from ClassID.
     Variable ClassID: 4 bytes (length), followed either by string or (if length is zero) 4-byte classID
     Variable TypeID: 4 bytes (length), followed either by string or (if length is zero) 4-byte typeID
     Variable enum: 4 bytes (length), followed either by string or (if length is zero) 4-byte enum
     */
    
    
    NSString *classIDString    = [stream readPSDString]; // Unicode string: name from ClassID.
    debug(@"enumclassIDString: '%@'", classIDString);
    
    if ([classIDString isEqualToString:@"textGridding"]) {
        [stream skipLength:56];
        return;
    }
    
    // ClassID: 4 bytes (length), followed either by string or (if length is zero) 4-byte classID
    uint32_t enumClassID;
    NSString *enumClassIDString   = [stream readPSDStringOrGetFourByteID:&enumClassID];
    FMUnused(enumClassIDString);
    
    debug(@"enumClassIDString: '%@'", enumClassIDString);
    debug(@"enumClassID: %@", FMPSDStringForHFSTypeCode(enumClassID));
    
    // TypeID: 4 bytes (length), followed either by string or (if length is zero) 4-byte typeID
    uint32_t enumTypeID;
    NSString *enumTypeIDString   = [stream readPSDStringOrGetFourByteID:&enumTypeID];
    (void)enumTypeIDString;
    debug(@"enumTypeIDString: '%@'", enumTypeIDString);
    debug(@"enumTypeID: %@", FMPSDStringForHFSTypeCode(enumTypeID));
    
    // enum: 4 bytes (length), followed either by string or (if length is zero) 4-byte enum
    uint32_t enumMarker = [stream readInt32];
    (void)enumMarker;
    FMAssert(enumMarker == 'enum');
    
    uint32_t enumValue;
    NSString *enumValueString   = [stream readPSDStringOrGetFourByteID:&enumValue];
    (void)enumValueString;
    debug(@"enumValueString: '%@'", enumValueString);
    debug(@"enumValue: %@", FMPSDStringForHFSTypeCode(enumValue));
}


- (BOOL)readStream:(FMPSDStream*)stream {
    
    
    // http://www.adobe.com/devnet-apps/photoshop/fileformatashtml/PhotoshopFileFormats.htm#50577411_21585
    
    // what's this guy for anyway?
    [stream readPSDString16];
    
    _classIdString = [stream readPSDStringOrGetFourByteID:&_classId];
    _itemCount = [stream readInt32];
    
    /*
     00005370  00 00 00 00 54 78 4c 72  00 00 00 06 00 00 00 00  |....TxLr........|
     00005380  54 78 74 20 54 45 58 54  00 00 00 0b 00 6d 00 6f  |Txt TEXT.....m.o|
     00005390  00 61 00 72 00 0d 01 00  00 63 00 6f 00 72 00 6e  |.a.r.....c.o.r.n|
     000053a0  00 00 00 00 00 0c 74 65  78 74 47 72 69 64 64 69  |......textGriddi|
     000053b0  6e 67 65 6e 75 6d 00 00  00 0c 74 65 78 74 47 72  |ngenum....textGr|
     000053c0  69 64 64 69 6e 67 00 00  00 00 4e 6f 6e 65 00 00  |idding....None..|
     000053d0  00 00 4f 72 6e 74 65 6e  75 6d 00 00 00 00 4f 72  |..Orntenum....Or|
     000053e0  6e 74 00 00 00 00 48 72  7a 6e 00 00 00 00 41 6e  |nt....Hrzn....An|
     000053f0  74 41 65 6e 75 6d 00 00  00 00 41 6e 6e 74 00 00  |tAenum....Annt..|
     00005400  00 00 41 6e 43 72 00 00  00 09 54 65 78 74 49 6e  |..AnCr....TextIn|
     00005410  64 65 78 6c 6f 6e 67 00  00 00 00 00 00 00 0a 45  |dexlong........E|
     00005420  6e 67 69 6e 65 44 61 74  61 74 64 74 61 00 00 25  |ngineDatatdta..%|
     00005430  41 0a 0a 3c 3c 0a 09 2f  45 6e 67 69 6e 65 44 69  |A..<<../EngineDi|
     00005440  63 74 0a 09 3c 3c 0a 09  09 2f 45 64 69 74 6f 72  |ct..<<.../Editor|
     00005450  0a 09 09 3c 3c 0a 09 09  09 2f 54 65 78 74 20 28  |...<<..../Text (|
     00005460  fe ff 00 6d 00 6f 00 61  00 72 00 0d 01 00 00 63  |...m.o.a.r.....c|
     00005470  00 6f 00 72 00 6e 00 0d  29 0a 09 09 3e 3e 0a 09  |.o.r.n..)...>>..|
     00005480  09 2f 50 61 72 61 67 72  61 70 68 52 75 6e 0a 09  |./ParagraphRun..|
     00005490  09 3c 3c 0a 09 09 09 2f  44 65 66 61 75 6c 74 52  |.<<..../DefaultR|
     */
     
    for (uint32_t i = 0; i < _itemCount; i++) {
        
        //debug(@"reading key/type #%d at offset %ld", i+1, [stream location]);
        
        // Key: 4 bytes ( length) followed either by string or (if length is zero) 4-byte key
        uint32_t type = 0;
        NSString *key = [stream readPSDStringOrGetFourByteID:&type];
        
        if (type == 'Txt ') {
            
            uint32_t textTag = [stream readInt32];
            (void)textTag;
            FMAssert(textTag == 'TEXT');
            
            NSString *layerText = [stream readPSDString16];
            
            if (layerText) {
                [_attributes setObject:layerText forKey:@"layerText"];
            }
            
            debug(@"layerText: '%@'", layerText);
            // ok...
        }
        else if (type == 'enum') {
            [self readEnumFromStream:stream];
        }
        else if (type == 'long') {
            uint32_t val = [stream readInt32];
            #pragma unused(val)
            //debug(@"Long val: %d", val);
        }
        else if (type == 'doub') {
            double val = [stream readDouble64];
            #pragma unused(val)
            //debug(@"double val: %f", val);
        }
        else if (type == 'tdta') {
            
            uint32_t size = [stream readInt32];
            [stream skipLength:size];
        }
        else if (type == 'Objc') {
            [FMPSDDescriptor descriptorWithStream:stream psd:_psd];
        }
        else if (type == 'Ornt') {
            
            
            uint32_t enumTag = [stream readInt32];
            (void)enumTag;
            FMAssert(enumTag == 'enum');
            
            uint32_t junkIntKey = 0;
            NSString *junkStringKey = [stream readPSDStringOrGetFourByteID:&junkIntKey];
            (void)junkStringKey; // shh, clang-sa, I know.
            
            FMAssert(junkIntKey == 'Ornt'); // ok, what other types might this be?
            
            junkIntKey = 0;
            junkStringKey = [stream readPSDStringOrGetFourByteID:&junkIntKey];
            (void)junkStringKey; // shh, clang-sa, I know.
            
            FMAssert(junkIntKey == 'Hrzn'); // ok, what other types might this be?
            
        }
        else if (type == 'AntA') {
            
            uint32_t enumTag = [stream readInt32];
            
            if (enumTag == 'enum') {
                uint32_t junkIntKey = 0;
                NSString *junkStringKey = [stream readPSDStringOrGetFourByteID:&junkIntKey];
                (void)junkStringKey; // shh, clang-sa, I know.

                // we don't do anything with this value right now - (antiAliasSharp(the 4 char key is null of course)|'Anno'(None)|'AnCr'(crisp)|'AnSt'(strong)|'AnSm'(smooth))
                junkIntKey = 0;
                junkStringKey = [stream readPSDStringOrGetFourByteID:&junkIntKey];

                debug(@"junkIntKey: %@", FMPSDStringForHFSTypeCode(junkIntKey));
                debug(@"junkStringKey: '%@'", junkStringKey);
            }
            else if (enumTag == 'bool') {
                [[self attributes] setObject:@([stream readInt8]) forKey:@"AntA"];
            }
            else {
                debug(@"Unexpected AntA tag: '%@'", FMPSDStringForHFSTypeCode(enumTag));
                FMAssert(NO);
            }

        }
        else if (type == 'null') {
            [stream readInt32];
        }
        else if ([key isEqualToString:@"textGridding"]) {
            FMAssert(!type);
            
            uint32_t enumTag = [stream readInt32];
            FMAssert(enumTag == 'enum');
            
            NSString *textGriddingString = [stream readPSDString];
            FMUnused(textGriddingString);
            FMAssert([textGriddingString isEqualToString:@"textGridding"]);
            
            enumTag = 0;
            NSString *textGriddingTagTypeStringWhatever = [stream readPSDStringOrGetFourByteID:&enumTag];
            FMUnused(textGriddingTagTypeStringWhatever);
            
            FMAssert(textGriddingTagTypeStringWhatever == NULL);
            
            FMAssert(enumTag == 'None' || enumTag == 'Rnd '); // OK, what other text gridding types are there?
            
        }
        else if ([key isEqualToString:@"bounds"] || [key isEqualToString:@"boundingBox"]) {
            
            uint32_t boundsKey = [stream readInt32];
            FMUnused(boundsKey);
            
            FMAssert(boundsKey == 'Objc');
            
            FMPSDDescriptor *d = [FMPSDDescriptor descriptorWithStream:stream psd:_psd];
            
            [[self attributes] setObject:d forKey:key];
            
                
                
            
            /*
            else if (boundsKey == 4) { // WTF REALLY?
                
                for (int boundsIndex = 0; boundsIndex < 4; boundsIndex++) {
                    
                    
                    uint32 boundsTag = 0;
                    NSString *boundsJunk = [stream readPSDStringOrGetFourByteID:&boundsTag];
                    FMAssert(!boundsJunk); // when is this ever the case?
                    
                    uint32 boundsTypeTag = [stream readInt32];
                    FMAssert(boundsTypeTag == 'UntF'); // Unit float
                    
                    //
                    
                    
                }
            }
            else {
                NSLog(@"Unknown boundsKey: %@ / %u", FMPSDStringForHFSTypeCode(boundsKey), boundsKey);
                FMAssert(NO);
            }
             
             */
            
        }
        
        else if ([key isEqualToString:@"warpStyle"] || [key isEqualToString:@"warpRotate"]) {
            
            uint32_t enumTag = [stream readInt32];
            FMUnused(enumTag);
            FMAssert(enumTag == 'enum');
            
            uint32_t junkIntKey = 0;
            NSString *junkStringKey = [stream readPSDStringOrGetFourByteID:&junkIntKey]; // Ornt for warpRotate - "warpStyle" for warpStyle.
            (void)junkStringKey; // shh, clang-sa, I know.
            
            junkIntKey = 0;
            junkStringKey = [stream readPSDStringOrGetFourByteID:&junkIntKey];
            
            (void)junkStringKey; // warpNone?
            
        }
        else if ([key isEqualToString:@"warpValue"] || [key isEqualToString:@"warpPerspective"] || [key isEqualToString:@"warpPerspectiveOther"]) {
            
            uint32_t enumTag = [stream readInt32];
            FMUnused(enumTag);
            FMAssert(enumTag == 'doub');
            
            double val = [stream readDouble64];
            FMUnused(val);
            
            debug(@"%@: %f", key, val);
            
            /*
            uint32 junkIntKey = 0;
            NSString *junkStringKey = [stream readPSDStringOrGetFourByteID:&junkIntKey];
            
            FMAssert([junkStringKey isEqualToString:@"warpStyle"]);
            
            junkIntKey = 0;
            junkStringKey = [stream readPSDStringOrGetFourByteID:&junkIntKey];
            
            (void)junkStringKey; // warpNone?
            */
        }
        else if ([key isEqualToString:@"EngineData"]) {
            
            uint32_t tdtaTag = [stream readInt32];
            FMUnused(tdtaTag);
            FMAssert(tdtaTag == 'tdta');
            
            debug(@"[stream location]: %ld", [stream location]);
            
            uint32_t textPropertiesLength = [stream readInt32];
            NSData *textPropertiesData = [stream readDataOfLength:textPropertiesLength];
            
            FMPSDTextEngineParser *parser = [FMPSDTextEngineParser new];
            [parser parseData:textPropertiesData];
            
            [[self attributes] setObject:parser forKey:key];
            
        }
        /*
        else if ([key isEqualToString:@"TextIndex"]) {
            uint32 longTag = [stream readInt32];
            FMAssert(longTag == 'long');
        }*/
        else if ([key length] || type > 0) {
            
            //NSLog(@"guessing for %@ / '%@' offset %ld", FMPSDStringForHFSTypeCode(type), key, [stream location]);
            NSString *attKey = key ? key : FMPSDStringForHFSTypeCode(type);
            
            uint32_t tag = [stream readInt32];
            if (tag == 'bool') {
                [[self attributes] setObject:@([stream readInt8]) forKey:attKey];
            }
            else if (tag == 'doub') {
                [[self attributes] setObject:@([stream readDouble64]) forKey:attKey];
            }
            else if (tag == 'long') {
                [[self attributes] setObject:@([stream readInt32]) forKey:attKey];
            }
            else if (tag == 'tdta') {
                uint32_t size = [stream readInt32];
                [stream skipLength:size];
            }
            else if (tag == 'Objc') {
                
                FMPSDDescriptor *d = [FMPSDDescriptor descriptorWithStream:stream psd:_psd];
                
                [[self attributes] setObject:d forKey:attKey];
                
            }
            else if (tag == 'UntF') {
                
                
                /*Units the following value is in. One of the following:
                 '#Ang' = angle: base degrees
                 '#Rsl' = density: base per inch
                 '#Rlt' = distance: base 72ppi
                 '#Nne' = none: coerced.
                 '#Prc'= percent: unit value
                 '#Pxl' = pixels: tagged unit value
                 
                 Actual value (double)
                 
                 */
                 
                uint32_t unitType = [stream readInt32];
                FMUnused(unitType);
                //NSLog(@"unitType: %@", FMPSDStringForHFSTypeCode(unitType));
                 
                // #Pnt isn't documented, but I'm going to assume it means "point".
                 
                FMAssert(unitType == '#Pnt' || unitType == '#Pxl' || unitType == '#Ang' || unitType == '#Prc' || unitType == '#Rsl' || unitType == '#Rlt' || unitType == '#Nne');
                
                double location = [stream readDouble64];
                
                debug(@"location: %f / %@ / %@", location, attKey, FMPSDStringForHFSTypeCode(unitType));
                
                [[self attributes] setObject:@(location) forKey:attKey];
                [[self units] setObject:@(unitType) forKey:attKey];
                
            }
            else if (tag == 'TEXT') {
                
                long loc = [stream location];
                NSString *text = [stream readPSDString16];
                if (!text) {
                    NSLog(@"Bad text at %ld", loc);
                    return NO;
                }
                
                [[self attributes] setObject:text forKey:attKey];
                
            }
            else if (tag == 'enum') {
                
                uint32_t enumTypeId;
                NSString *enumTypeString = [stream readPSDStringOrGetFourByteID:&enumTypeId];
                FMUnused(enumTypeString);
                
                uint32_t enumValueId;
                NSString *enumValueString = [stream readPSDStringOrGetFourByteID:&enumValueId];
                
                NSString *value = enumValueString ? enumValueString : FMPSDStringForHFSTypeCode(enumValueId);
                if (value) {
                    [[self attributes] setObject:value forKey:attKey];
                }

            }
            else if (tag == 'VlLs') {
                
                uint32_t listCount = [stream readInt32];
                NSMutableArray *list = [NSMutableArray arrayWithCapacity:listCount];
                
                for (uint32_t li = 0; li < listCount; li++) {
                    uint32_t itemType = [stream readInt32];
                    if (itemType == 'Objc') {
                        FMPSDDescriptor *d = [FMPSDDescriptor descriptorWithStream:stream psd:_psd];
                        if (d) {
                            [list addObject:d];
                        }
                    }
                    else if (itemType == 'doub') {
                        [list addObject:@([stream readDouble64])];
                    }
                    else if (itemType == 'long') {
                        [list addObject:@([stream readInt32])];
                    }
                    else if (itemType == 'TEXT') {
                        NSString *text = [stream readPSDString16];
                        if (text) {
                            [list addObject:text];
                        }
                    }
                    else if (itemType == 'bool') {
                        [list addObject:@([stream readInt8])];
                    }
                    else if (itemType == 'enum') {
                        uint32_t enumTypeId;
                        [stream readPSDStringOrGetFourByteID:&enumTypeId];
                        uint32_t enumValueId;
                        NSString *enumValueString = [stream readPSDStringOrGetFourByteID:&enumValueId];
                        NSString *value = enumValueString ? enumValueString : FMPSDStringForHFSTypeCode(enumValueId);
                        if (value) {
                            [list addObject:value];
                        }
                    }
                    else if (itemType == 'UntF') {
                        [stream readInt32]; // unit type
                        [list addObject:@([stream readDouble64])];
                    }
                    else {
                        debug(@"Unknown VlLs item type: '%@'", FMPSDStringForHFSTypeCode(itemType));
                        FMAssert(NO);
                        return NO;
                    }
                }
                
                [[self attributes] setObject:list forKey:attKey];
                
            }
            else {
                debug(@"uknown tag: '%@' attKey: '%@'", FMPSDStringForHFSTypeCode(tag), attKey);
                FMAssert(NO);
                return NO;
            }
        }
        else {
            NSLog(@"Unknown type: %@ / '%@'", FMPSDStringForHFSTypeCode(type), key);
            FMAssert(NO);
            return NO;
        }
    }
    
    return YES;
}

- (NSString *)description {
    return [NSString stringWithFormat:@"%@:\n%@", [super description], [self attributes]];
}

- (NSArray<NSDictionary *> *)contourPointsForKey:(NSString *)key {
    
    NSArray *linear = @[@{@"x": @(0), @"y": @(0), @"corner": @(NO)}, @{@"x": @(255), @"y": @(255), @"corner": @(NO)}];
    
    FMPSDDescriptor *contour = [[self attributes] objectForKey:key];
    if (![contour isKindOfClass:[FMPSDDescriptor class]]) {
        return linear;
    }
    
    NSArray *curve = [[contour attributes] objectForKey:@"Crv "];
    if (![curve isKindOfClass:[NSArray class]]) {
        return linear;
    }
    
    NSMutableArray *points = [NSMutableArray array];
    
    for (FMPSDDescriptor *point in curve) {
        
        if (![point isKindOfClass:[FMPSDDescriptor class]]) {
            continue;
        }
        
        NSDictionary *atts = [point attributes];
        id x = [atts objectForKey:@"Hrzn"];
        id y = [atts objectForKey:@"Vrtc"];
        
        // "Cnty" (continuity) is only written, as NO, for corner points.
        NSNumber *continuous = [atts objectForKey:@"Cnty"];
        BOOL corner = continuous ? ![continuous boolValue] : NO;
        
        [points addObject:@{@"x": @([x isKindOfClass:[NSNumber class]] ? [x doubleValue] : 0),
                            @"y": @([y isKindOfClass:[NSNumber class]] ? [y doubleValue] : 0),
                            @"corner": @(corner)}];
    }
    
    return [points count] >= 2 ? points : linear;
}

- (CGFloat)encodedColorComponent:(CGFloat)component {
    
    if (_psd) {
        return [_psd encodedColorComponent:component];
    }
    
    return component;
}

@end
