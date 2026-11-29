/* -*-objc-*-
   GSMarkupTagView.j - <view>, base of all view tags

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * Attributes common to all views:
 *
 *   x, y, width, height     hardcoded frame (otherwise sized to content)
 *   halign / valign         expand | wexpand | min | center | max
 *                           (also left/right, top/bottom)
 *   hexpand / vexpand       shorthand for halign/valign="expand"
 *   hborder, vborder, border, proportion   used by the enclosing box
 *   autoresizingMask        legacy, e.g. "hw" or "xXyY"
 *   autoresizesSubviews, hidden, toolTip, backgroundColor, alphaValue,
 *   tag, clipsToBounds, instanceOf
 *
 * A plain <view> adds its content as subviews.
 */

@import <AppKit/AppKit.j>
@import "GSAutoLayoutDefaults.j"
@import "CPViewSize.j"
@import "GSMarkupTagObjectAdditions.j"

var GSHorizontalAlignmentValues = nil,
    GSVerticalAlignmentValues = nil;

function GSAlignmentValues(isVertical)
{
    if (!GSHorizontalAlignmentValues)
    {
        GSHorizontalAlignmentValues = {
            "expand": GSAutoLayoutExpand, "wexpand": GSAutoLayoutWeakExpand,
            "min": GSAutoLayoutAlignMin, "left": GSAutoLayoutAlignMin,
            "center": GSAutoLayoutAlignCenter,
            "max": GSAutoLayoutAlignMax, "right": GSAutoLayoutAlignMax
        };

        /* Cappuccino views are flipped: "top" is the minimum y.  */
        GSVerticalAlignmentValues = {
            "expand": GSAutoLayoutExpand, "wexpand": GSAutoLayoutWeakExpand,
            "min": GSAutoLayoutAlignMin, "top": GSAutoLayoutAlignMin,
            "center": GSAutoLayoutAlignCenter,
            "max": GSAutoLayoutAlignMax, "bottom": GSAutoLayoutAlignMax
        };
    }

    return isVertical ? GSVerticalAlignmentValues : GSHorizontalAlignmentValues;
}


@implementation GSMarkupTagView : GSMarkupTagObject

+ (CPString)tagName
{
    return @"view";
}

+ (Class)platformObjectClass
{
    return [CPView class];
}

+ (BOOL)useInstanceOfAttribute
{
    return YES;
}

+ (CPArray)localizableAttributes
{
    return [@"toolTip"];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"toolTip",          GSMarkupLocalizedAttribute, @selector(setToolTip:)),
        GSAttr(@"hidden",           GSMarkupBoolAttribute,      @selector(setHidden:)),
        GSAttr(@"backgroundColor",  GSMarkupColorAttribute,     @selector(setBackgroundColor:)),
        GSAttr(@"alphaValue",       GSMarkupFloatAttribute,     @selector(setAlphaValue:)),
        GSAttr(@"tag",              GSMarkupIntAttribute,       @selector(setTag:)),
        GSAttr(@"clipsToBounds",    GSMarkupBoolAttribute,      @selector(setClipsToBounds:)),
        GSAttr(@"identifier",       GSMarkupStringAttribute,    @selector(setIdentifier:))
    ]);
}

/*!
    Start with the hardcoded size if any, otherwise 100x100 (a zero size
    easily leads to subviews with negative sizes).
*/
- (CGRect)_initialFrame
{
    var frame = CGRectMake(0, 0, 100, 100),
        width = parseFloat([_attributes objectForKey:@"width"]),
        height = parseFloat([_attributes objectForKey:@"height"]);

    if (width > 0)
        frame.size.width = width;

    if (height > 0)
        frame.size.height = height;

    return frame;
}

- (id)initPlatformObject:(id)aPlatformObject
{
    return [aPlatformObject initWithFrame:[self _initialFrame]];
}

/*!
    Done after all other initialisation; subclasses calling super must do
    so at the end of their own -postInitPlatformObject:.
*/
- (id)postInitPlatformObject:(id)aPlatformObject
{
    if (!aPlatformObject)
        return nil;

    /* Subviews first, so that sizing to content takes them into account.  */
    if ([self class] === [GSMarkupTagView class] || [self shouldTreatContentAsSubviews])
    {
        /* In markup order: later views appear above earlier ones.  */
        var content = [self tagContent];

        for (var i = 0; i < content.length; i++)
        {
            var view = [content[i] platformObject];

            if ([view isKindOfClass:[CPView class]])
                [aPlatformObject addSubview:view];
        }
    }

    [self _applyFrameToView:aPlatformObject];
    [self _applyAutoresizingToView:aPlatformObject];

    return aPlatformObject;
}

- (void)_applyFrameToView:(CPView)aView
{
    var attributes = _attributes;

    if ([attributes objectForKey:@"width"] === nil || [attributes objectForKey:@"height"] === nil)
        [aView sizeToFitContent];

    var frame = [aView frame],
        needToSetFrame = NO,
        x = parseFloat([attributes objectForKey:@"x"]),
        y = parseFloat([attributes objectForKey:@"y"]),
        width = parseFloat([attributes objectForKey:@"width"]),
        height = parseFloat([attributes objectForKey:@"height"]);

    if (!isNaN(x))
    {
        frame.origin.x = x;
        needToSetFrame = YES;
    }

    if (!isNaN(y))
    {
        frame.origin.y = y;
        needToSetFrame = YES;
    }

    if (width > 0)
    {
        frame.size.width = width;
        needToSetFrame = YES;
    }

    if (height > 0)
    {
        frame.size.height = height;
        needToSetFrame = YES;
    }

    if (needToSetFrame)
        [aView setFrame:frame];
}

/*
 * Autoresizing masks only matter for views placed directly inside a CPBox
 * or a plain view: translate the autolayout alignment into the equivalent
 * mask so that e.g. halign="center" keeps the view centred in a growing box.
 */
- (void)_applyAutoresizingToView:(CPView)aView
{
    var mask = 0,
        hAlignment = [self gsAutoLayoutHAlignment],
        vAlignment = [self gsAutoLayoutVAlignment];

    if (hAlignment === GSAutoLayoutAlignmentUnset)
        hAlignment = [aView autolayoutDefaultHorizontalAlignment];

    if (vAlignment === GSAutoLayoutAlignmentUnset)
        vAlignment = [aView autolayoutDefaultVerticalAlignment];

    switch (hAlignment)
    {
        case GSAutoLayoutExpand:
        case GSAutoLayoutWeakExpand:    mask |= CPViewWidthSizable; break;
        case GSAutoLayoutAlignMin:      mask |= CPViewMaxXMargin; break;
        case GSAutoLayoutAlignCenter:   mask |= CPViewMinXMargin | CPViewMaxXMargin; break;
        case GSAutoLayoutAlignMax:      mask |= CPViewMinXMargin; break;
    }

    switch (vAlignment)
    {
        case GSAutoLayoutExpand:
        case GSAutoLayoutWeakExpand:    mask |= CPViewHeightSizable; break;
        case GSAutoLayoutAlignMin:      mask |= CPViewMaxYMargin; break;
        case GSAutoLayoutAlignCenter:   mask |= CPViewMinYMargin | CPViewMaxYMargin; break;
        case GSAutoLayoutAlignMax:      mask |= CPViewMinYMargin; break;
    }

    /* Legacy explicit mask: h w x X y Y.  */
    var maskString = [_attributes objectForKey:@"autoresizingMask"];

    if (maskString !== nil)
    {
        var letters = { "h": CPViewHeightSizable, "w": CPViewWidthSizable,
                        "x": CPViewMinXMargin, "X": CPViewMaxXMargin,
                        "y": CPViewMinYMargin, "Y": CPViewMaxYMargin };

        mask = 0;

        for (var i = 0; i < maskString.length; i++)
            if (letters.hasOwnProperty(maskString.charAt(i)))
                mask |= letters[maskString.charAt(i)];
    }

    [aView setAutoresizingMask:mask];

    /* Only for people using the legacy OpenStep autoresizing system.  */
    var autoresizesSubviews = [self boolValueForAttribute:@"autoresizesSubviews"];

    if (autoresizesSubviews !== -1)
        [aView setAutoresizesSubviews:autoresizesSubviews === 1];
}

/*! Return YES to add the tag content as subviews.  */
- (BOOL)shouldTreatContentAsSubviews
{
    return NO;
}

- (int)_alignmentForAttribute:(CPString)anAttribute expandAttribute:(CPString)anExpandAttribute vertical:(BOOL)isVertical
{
    if ([self boolValueForAttribute:anExpandAttribute] === 1)
        return GSAutoLayoutExpand;

    var value = [_attributes objectForKey:anAttribute];

    if (value === nil)
        return GSAutoLayoutAlignmentUnset;

    var values = GSAlignmentValues(isVertical);

    if (values.hasOwnProperty(value))
        return values[value];

    CPLog.warn("<" + [[self class] tagName] + ">: unknown " + anAttribute + " '" + value + "'");

    return GSAutoLayoutAlignmentUnset;
}

/*! The horizontal alignment from the markup, or GSAutoLayoutAlignmentUnset (255).  */
- (int)gsAutoLayoutHAlignment
{
    return [self _alignmentForAttribute:@"halign" expandAttribute:@"hexpand" vertical:NO];
}

/*! The vertical alignment from the markup, or GSAutoLayoutAlignmentUnset (255).  */
- (int)gsAutoLayoutVAlignment
{
    return [self _alignmentForAttribute:@"valign" expandAttribute:@"vexpand" vertical:YES];
}

@end
