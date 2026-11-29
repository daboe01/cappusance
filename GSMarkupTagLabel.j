/* -*-objc-*-
   GSMarkupTagLabel.j - <label>

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * <label font="bold" size="15" textColor="#333" backgroundColor="#F5F7F8"
 *        margin="6" wordWrap="yes" selectable="no" textAlignment="center">
 *     Text
 * </label>
 *
 * The text comes from stringValue, title, or the tag content.  margin
 * becomes the content inset and the border used by enclosing boxes.
 */

@import "GSMarkupTagControl.j"

/* A non-editable text field that never takes the keyboard focus.  */
@implementation FSLabel : CPTextField

- (BOOL)acceptsFirstResponder
{
    return NO;
}

/* Left aligned in vertical boxes ...  */
- (GSAutoLayoutAlignment)autolayoutDefaultHorizontalAlignment
{
    return GSAutoLayoutAlignMin;
}

/* ... vertically centred in horizontal ones.  */
- (GSAutoLayoutAlignment)autolayoutDefaultVerticalAlignment
{
    return GSAutoLayoutAlignCenter;
}

@end


@implementation GSMarkupTagLabel : GSMarkupTagView

+ (CPString)tagName
{
    return @"label";
}

+ (Class)platformObjectClass
{
    return [FSLabel class];
}

+ (CPArray)localizableAttributes
{
    return [@"stringValue", @"title", @"toolTip"];
}

+ (CPArray)attributeSpecs
{
    GSControlValueTables();

    return [super attributeSpecs].concat([
        GSAttr(@"align",            GSMarkupEnumAttribute,  @selector(setAlignment:),       GSTextAlignmentValues),
        GSAttr(@"textAlignment",    GSMarkupEnumAttribute,  @selector(setAlignment:),       GSTextAlignmentValues),
        GSAttr(@"lineBreakMode",    GSMarkupEnumAttribute,  @selector(setLineBreakMode:),   GSLineBreakModeValues),
        GSAttr(@"controlSize",      GSMarkupEnumAttribute,  @selector(setControlSize:),     GSControlSizeValues)
    ]);
}

- (id)initPlatformObject:(id)aPlatformObject
{
    aPlatformObject = [super initPlatformObject:aPlatformObject];

    [aPlatformObject setEditable:NO];
    [aPlatformObject setBezeled:NO];
    [aPlatformObject setBordered:NO];

    /* margin: content inset, and border for the enclosing box.  */
    var margin = [_attributes objectForKey:@"margin"] || [_attributes objectForKey:@"border"],
        marginValue = parseFloat(margin);

    if (!isNaN(marginValue))
    {
        [self setDefaultValue:margin forAttribute:@"border"];
        [self setDefaultValue:margin forAttribute:@"hborder"];
        [self setDefaultValue:margin forAttribute:@"vborder"];
        [aPlatformObject setValue:CGInsetMake(marginValue, marginValue, marginValue, marginValue) forThemeAttribute:@"content-inset"];
    }

    /* Text: stringValue, title or content.  */
    var text = [self localizedStringValueForAttribute:@"stringValue"];

    if (!text || ![text length])
        text = [self localizedStringValueForAttribute:@"title"];

    if ((!text || ![text length]) && [self textContent])
        text = [self localizedString:[self textContent]];

    if (text)
        [aPlatformObject setStringValue:text];

    var font = [self fontValueForAttribute:@"font"];

    if (font)
        [aPlatformObject setFont:font];

    var textColor = [self colorValueForAttribute:[_attributes objectForKey:@"textColor"] ? @"textColor" : @"color"];

    if (textColor)
        [aPlatformObject setTextColor:textColor];

    var background = [self colorValueForAttribute:[_attributes objectForKey:@"backgroundColor"] ? @"backgroundColor" : @"bgColor"];

    [aPlatformObject setDrawsBackground:!!background];

    if (background)
        [aPlatformObject setBackgroundColor:background];

    [aPlatformObject setLineBreakMode:([self boolValueForAttribute:@"wordWrap"] === 1) ? CPLineBreakByWordWrapping : CPLineBreakByClipping];
    [aPlatformObject setSelectable:[self boolValueForAttribute:@"selectable"] !== 0];

    return aPlatformObject;
}

- (id)postInitPlatformObject:(id)aPlatformObject
{
    /* Fit the text and font before the generic sizing.  */
    [aPlatformObject sizeToFit];

    return [super postInitPlatformObject:aPlatformObject];
}

/*! Legacy helper, kept for subclasses.  */
- (CPColor)parseColorString:(CPString)aColorString
{
    return GSColorFromString(aColorString);
}

@end
