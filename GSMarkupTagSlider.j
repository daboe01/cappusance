/* -*-objc-*-
   GSMarkupTagSlider.j - <slider>

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * <slider min="0" max="100" current="50" numberOfTickMarks="11"
 *         allowsTickMarkValuesOnly="yes" tickMarkPosition="below|above|left|right"
 *         sliderType="linear|circular" altIncrementValue="5" trackFillColor="blue"/>
 *
 * Default size 83x16 (like Gorm); make it taller than wide for a vertical slider.
 */

@import "GSMarkupTagControl.j"

@implementation GSMarkupTagSlider : GSMarkupTagControl

+ (CPString)tagName
{
    return @"slider";
}

+ (Class)platformObjectClass
{
    return [CPSlider class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"min",                      GSMarkupFloatAttribute, @selector(setMinValue:)),
        GSAttr(@"max",                      GSMarkupFloatAttribute, @selector(setMaxValue:)),
        GSAttr(@"current",                  GSMarkupFloatAttribute, @selector(setDoubleValue:)),
        GSAttr(@"altIncrementValue",        GSMarkupFloatAttribute, @selector(setAltIncrementValue:)),
        GSAttr(@"numberOfTickMarks",        GSMarkupIntAttribute,   @selector(setNumberOfTickMarks:)),
        GSAttr(@"allowsTickMarkValuesOnly", GSMarkupBoolAttribute,  @selector(setAllowsTickMarkValuesOnly:)),
        GSAttr(@"tickMarkPosition",         GSMarkupEnumAttribute,  @selector(setTickMarkPosition:), {
            "below": GSConstant("CPTickMarkPositionBelow", "CPTickMarkBelow"),
            "above": GSConstant("CPTickMarkPositionAbove", "CPTickMarkAbove"),
            "left": GSConstant("CPTickMarkPositionLeading", "CPTickMarkLeft"),
            "right": GSConstant("CPTickMarkPositionTrailing", "CPTickMarkRight") }),
        GSAttr(@"sliderType",               GSMarkupEnumAttribute,  @selector(setSliderType:), {
            "linear": GSConstant("CPLinearSlider"), "circular": GSConstant("CPCircularSlider") }),
        GSAttr(@"trackFillColor",           GSMarkupColorAttribute, @selector(setTrackFillColor:))
    ]);
}

- (id)initPlatformObject:(id)aPlatformObject
{
    [self setDefaultValue:@"16" forAttribute:@"height"];
    [self setDefaultValue:@"83" forAttribute:@"width"];

    return [super initPlatformObject:aPlatformObject];
}

@end
