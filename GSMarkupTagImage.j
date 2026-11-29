/* -*-objc-*-
   GSMarkupTagImage.j - <image>

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * <image name="logo" />                     named image
 * <image ressource="images/logo.png" />     file in the resources (also "resource", "src")
 * <image image="icon:home:32" />            any image reference (see -imageValueForAttribute:)
 *
 * scaling="none|proportionally|toFit|upOrDown", imageAlignment="center|top|
 * topLeft|topRight|left|bottom|bottomLeft|bottomRight|right", editable,
 * hasShadow.  Default size 100x100.
 */

@import <AppKit/CPImageView.j>
@import "GSMarkupTagControl.j"

/* Keeps the bounds in sync with the image so it can be scaled by the frame.  */
@implementation CPImageViewProp : CPImageView

- (void)setObjectValue:(id)anImage
{
    var size = anImage ? [anImage size] : nil;

    if (size && size.width > 0 && size.height > 0)
        [self setBounds:CGRectMake(0, 0, size.width, size.height)];

    [super setObjectValue:anImage];
}

@end


@implementation GSMarkupTagImage : GSMarkupTagControl

+ (CPString)tagName
{
    return @"image";
}

+ (Class)platformObjectClass
{
    return [CPImageViewProp class];
}

+ (CPArray)attributeSpecs
{
    var scaling = {
            "none": GSConstant("CPImageScaleNone", "CPScaleNone"),
            "proportionally": GSConstant("CPScaleProportionally", "CPImageScaleProportionallyDown"),
            "down": GSConstant("CPImageScaleProportionallyDown", "CPScaleProportionally"),
            "toFit": GSConstant("CPScaleToFit", "CPImageScaleAxesIndependently"),
            "upOrDown": GSConstant("CPImageScaleProportionallyUpOrDown")
        },
        alignment = {
            "center": CPImageAlignCenter, "top": CPImageAlignTop, "topLeft": CPImageAlignTopLeft,
            "topRight": CPImageAlignTopRight, "left": CPImageAlignLeft, "bottom": CPImageAlignBottom,
            "bottomLeft": CPImageAlignBottomLeft, "bottomRight": CPImageAlignBottomRight, "right": CPImageAlignRight
        };

    return [super attributeSpecs].concat([
        GSAttr(@"editable",         GSMarkupBoolAttribute,  @selector(setEditable:)),
        GSAttr(@"hasShadow",        GSMarkupBoolAttribute,  @selector(setHasShadow:)),
        GSAttr(@"scaling",          GSMarkupEnumAttribute,  @selector(setImageScaling:), scaling),
        GSAttr(@"imageAlignment",   GSMarkupEnumAttribute,  @selector(setImageAlignment:), alignment),
        GSAttr(@"alignment",        GSMarkupEnumAttribute,  @selector(setImageAlignment:), alignment),
        GSAttr(@"image",            GSMarkupImageAttribute, @selector(setImage:))
    ]);
}

- (id)initPlatformObject:(id)aPlatformObject
{
    [self setDefaultValue:@"100" forAttribute:@"width"];
    [self setDefaultValue:@"100" forAttribute:@"height"];

    aPlatformObject = [super initPlatformObject:aPlatformObject];

    /* Uneditable unless asked for.  */
    [aPlatformObject setEditable:NO];

    var name = [_attributes objectForKey:@"name"],
        file = [_attributes objectForKey:@"ressource"] || [_attributes objectForKey:@"resource"] || [_attributes objectForKey:@"src"];

    if (name)
        [aPlatformObject setImage:[CPImage imageNamed:name]];

    if (file)
    {
        var path = /^([a-z]+:|\/)/i.test(file) ? file : [[CPBundle mainBundle] pathForResource:file];
        [aPlatformObject setImage:[[CPImage alloc] initWithContentsOfFile:path]];
    }

    return aPlatformObject;
}

@end
