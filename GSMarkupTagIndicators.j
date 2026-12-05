/* -*-objc-*-
   GSMarkupTagIndicators.j - <levelIndicator>, <stepper>, <progressIndicator>

   Author: Daniel Boehringer

   This library is free software; you can redistribute it and/or
   modify it under the terms of the GNU Library General Public
   License as published by the Free Software Foundation; either
   version 2 of the License, or (at your option) any later version.
*/

@import "GSMarkupTagControl.j"

/*
 * <levelIndicator min="0" max="10" warning="7" critical="9" current="3"
 *                 style="continuous|discrete|relevancy|rating"
 *                 numberOfTickMarks="11" numberOfMajorTickMarks="3"
 *                 tickMarkPosition="below|above" editable="no"/>
 * Default size 250x25.
 */
@implementation GSMarkupTagLevelIndicator : GSMarkupTagControl

+ (CPString)tagName
{
    return @"levelIndicator";
}

+ (Class)platformObjectClass
{
    return [CPLevelIndicator class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"min",                      GSMarkupFloatAttribute, @selector(setMinValue:)),
        GSAttr(@"max",                      GSMarkupFloatAttribute, @selector(setMaxValue:)),
        GSAttr(@"warning",                  GSMarkupFloatAttribute, @selector(setWarningValue:)),
        GSAttr(@"critical",                 GSMarkupFloatAttribute, @selector(setCriticalValue:)),
        GSAttr(@"current",                  GSMarkupFloatAttribute, @selector(setDoubleValue:)),
        GSAttr(@"numberOfTickMarks",        GSMarkupIntAttribute,   @selector(setNumberOfTickMarks:)),
        GSAttr(@"numberOfMajorTickMarks",   GSMarkupIntAttribute,   @selector(setNumberOfMajorTickMarks:)),
        GSAttr(@"editable",                 GSMarkupBoolAttribute,  @selector(setEditable:)),
        GSAttr(@"tickMarkPosition",         GSMarkupEnumAttribute,  @selector(setTickMarkPosition:), {
            "below": GSConstant("CPTickMarkPositionBelow", "CPTickMarkBelow"),
            "above": GSConstant("CPTickMarkPositionAbove", "CPTickMarkAbove") }),
        GSAttr(@"style",                    GSMarkupEnumAttribute,  @selector(setLevelIndicatorStyle:), {
            "relevancy": GSConstant("CPRelevancyLevelIndicatorStyle"),
            "continuous": GSConstant("CPContinuousCapacityLevelIndicatorStyle"),
            "discrete": GSConstant("CPDiscreteCapacityLevelIndicatorStyle"),
            "rating": GSConstant("CPRatingLevelIndicatorStyle") })
    ]);
}

- (id)initPlatformObject:(id)aPlatformObject
{
    [self setDefaultValue:@"25" forAttribute:@"height"];
    [self setDefaultValue:@"250" forAttribute:@"width"];

    return [super initPlatformObject:aPlatformObject];
}

@end


/*
 * <stepper min="0" max="10" current="1" increment="1" valueWraps="no" autorepeat="yes"/>
 */
@implementation GSMarkupTagStepper : GSMarkupTagControl

+ (CPString)tagName
{
    return @"stepper";
}

+ (Class)platformObjectClass
{
    return [CPStepper class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"min",          GSMarkupFloatAttribute, @selector(setMinValue:)),
        GSAttr(@"max",          GSMarkupFloatAttribute, @selector(setMaxValue:)),
        GSAttr(@"increment",    GSMarkupFloatAttribute, @selector(setIncrement:)),
        GSAttr(@"valueWraps",   GSMarkupBoolAttribute,  @selector(setValueWraps:)),
        GSAttr(@"autorepeat",   GSMarkupBoolAttribute,  @selector(setAutorepeat:)),
        GSAttr(@"current",      GSMarkupFloatAttribute, @selector(setDoubleValue:))
    ]);
}

@end


/*
 * <progressIndicator style="bar|spinning" indeterminate="yes" min="0"
 *                    max="100" current="10" displayedWhenStopped="no"
 *                    controlSize="mini|small|regular" animating="yes"/>
 *
 * Spinning indicators default to a mini 16x16 spinner hidden when stopped;
 * bars default to a height of 20.
 */
@implementation GSMarkupTagProgressIndicator : GSMarkupTagView

+ (CPString)tagName
{
    return @"progressIndicator";
}

+ (Class)platformObjectClass
{
    return [CPProgressIndicator class];
}

+ (CPArray)attributeSpecs
{
    GSControlValueTables();

    return [super attributeSpecs].concat([
        GSAttr(@"indeterminate",        GSMarkupBoolAttribute,  @selector(setIndeterminate:)),
        GSAttr(@"min",                  GSMarkupFloatAttribute, @selector(setMinValue:)),
        GSAttr(@"max",                  GSMarkupFloatAttribute, @selector(setMaxValue:)),
        GSAttr(@"current",              GSMarkupFloatAttribute, @selector(setDoubleValue:)),
        GSAttr(@"displayedWhenStopped", GSMarkupBoolAttribute,  @selector(setDisplayedWhenStopped:)),
        GSAttr(@"bezeled",              GSMarkupBoolAttribute,  @selector(setBezeled:)),
        GSAttr(@"controlSize",          GSMarkupEnumAttribute,  @selector(setControlSize:), GSControlSizeValues)
    ]);
}

- (BOOL)_isBar
{
    var style = [_attributes objectForKey:@"style"];
    return style === @"bar" || style === @"Bar";
}

- (id)initPlatformObject:(id)aPlatformObject
{
    if ([self _isBar])
        [self setDefaultValue:@"20" forAttribute:@"height"];
    else
    {
        [self setDefaultValue:@"16" forAttribute:@"height"];
        [self setDefaultValue:@"16" forAttribute:@"width"];
    }

    aPlatformObject = [super initPlatformObject:aPlatformObject];

    if ([self _isBar])
    {
        [aPlatformObject setStyle:CPProgressIndicatorBarStyle];
        [aPlatformObject setDisplayedWhenStopped:YES];
    }
    else
    {
        [aPlatformObject setStyle:CPProgressIndicatorSpinningStyle];
        [aPlatformObject setIndeterminate:YES];
        [aPlatformObject setDisplayedWhenStopped:NO];
        [aPlatformObject setControlSize:CPMiniControlSize];
    }

    return aPlatformObject;
}

- (id)postInitPlatformObject:(id)aPlatformObject
{
    aPlatformObject = [super postInitPlatformObject:aPlatformObject];

    if ([self boolValueForAttribute:@"animating"] === 1)
        [aPlatformObject startAnimation:nil];

    return aPlatformObject;
}

@end


/* The historical misspelling, kept for existing markup and code.  */
@implementation GSMarkupTagProgresIndicator : GSMarkupTagProgressIndicator

+ (CPString)tagName
{
    return @"progresIndicator";
}

@end
