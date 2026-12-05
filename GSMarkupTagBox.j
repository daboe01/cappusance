/* -*-objc-*-
   GSMarkupTagBox.j - <box>

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * <box title="Address" titlePosition="top" borderType="line"
 *      boxType="custom" fillColor="#F5F5F5" borderColor="gray"
 *      borderWidth="1" cornerRadius="4" contentViewMargins="8 8">
 *    <vbox> ... </vbox>
 * </box>
 *
 * The box has a single content view.  hasBorder="no" is the legacy way of
 * saying borderType="none".
 */

@import "GSMarkupTagView.j"

/* Holds the real content view and takes over its autolayout defaults.  */
@implementation GSMarkupBoxContentView : CPView

- (CPView)firstSubview
{
    var subviews = [self subviews];
    return [subviews count] ? subviews[0] : nil;
}

/* Only used when setting the box up.  */
- (void)sizeToFit
{
    var firstSubview = [self firstSubview];

    [self setAutoresizesSubviews:NO];
    [self setFrameSize:firstSubview ? [firstSubview frameSize] : CGSizeMake(50, 50)];
    [self setAutoresizesSubviews:YES];
}

- (GSAutoLayoutAlignment)autolayoutDefaultVerticalAlignment
{
    var firstSubview = [self firstSubview];
    return firstSubview ? [firstSubview autolayoutDefaultVerticalAlignment] : [super autolayoutDefaultVerticalAlignment];
}

- (GSAutoLayoutAlignment)autolayoutDefaultHorizontalAlignment
{
    var firstSubview = [self firstSubview];
    return firstSubview ? [firstSubview autolayoutDefaultHorizontalAlignment] : [super autolayoutDefaultHorizontalAlignment];
}

@end


@implementation GSMarkupTagBox : GSMarkupTagView

+ (CPString)tagName
{
    return @"box";
}

+ (Class)platformObjectClass
{
    return [CPBox class];
}

+ (CPArray)localizableAttributes
{
    return [@"title", @"toolTip"];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"titlePosition",        GSMarkupEnumAttribute,  @selector(setTitlePosition:), {
            "none": CPNoTitle, "aboveTop": CPAboveTop, "top": CPAtTop, "belowTop": CPBelowTop,
            "aboveBottom": CPAboveBottom, "bottom": CPAtBottom, "belowBottom": CPBelowBottom }),
        GSAttr(@"borderType",           GSMarkupEnumAttribute,  @selector(setBorderType:), {
            "none": CPNoBorder, "line": CPLineBorder, "bezel": CPBezelBorder, "groove": CPGrooveBorder }),
        GSAttr(@"boxType",              GSMarkupEnumAttribute,  @selector(setBoxType:), {
            "primary": CPBoxPrimary, "secondary": CPBoxSecondary, "separator": CPBoxSeparator,
            "oldStyle": CPBoxOldStyle, "custom": CPBoxCustom }),
        GSAttr(@"fillColor",            GSMarkupColorAttribute, @selector(setFillColor:)),
        GSAttr(@"borderColor",          GSMarkupColorAttribute, @selector(setBorderColor:)),
        GSAttr(@"borderWidth",          GSMarkupFloatAttribute, @selector(setBorderWidth:)),
        GSAttr(@"cornerRadius",         GSMarkupFloatAttribute, @selector(setCornerRadius:)),
        GSAttr(@"titleFont",            GSMarkupFontAttribute,  @selector(setTitleFont:)),
        GSAttr(@"titleColor",           GSMarkupColorAttribute, @selector(setTitleColor:)),
        GSAttr(@"transparent",          GSMarkupBoolAttribute,  @selector(setTransparent:)),
        GSAttr(@"contentViewMargins",   GSMarkupSizeAttribute,  @selector(setContentViewMargins:))
    ]);
}

- (id)initPlatformObject:(id)aPlatformObject
{
    aPlatformObject = [aPlatformObject initWithFrame:[self _initialFrame]];

    var title = [self localizedStringValueForAttribute:@"title"];

    if (title !== nil)
    {
        [aPlatformObject setTitlePosition:CPAtTop];
        [aPlatformObject setTitle:title];
    }
    else
        [aPlatformObject setTitlePosition:CPNoTitle];

    if ([self boolValueForAttribute:@"hasBorder"] === 0)
        [aPlatformObject setBorderType:CPNoBorder];

    var content = [self tagContent],
        subview = content.length ? [content[0] platformObject] : nil;

    if ([subview isKindOfClass:[CPView class]])
    {
        var contentView = [[GSMarkupBoxContentView alloc] initWithFrame:CGRectMakeZero()];

        [contentView addSubview:subview];
        [contentView sizeToFit];
        [aPlatformObject setContentView:contentView];
    }

    return aPlatformObject;
}

/*
 * CPBox cannot track the autolayout flags of its content, so if the
 * content has hardcoded flags we report them here: expanding content makes
 * the box expand, otherwise the box is centred.
 */
- (int)_alignmentFromContent:(int)aFlag usingSelector:(SEL)aSelector
{
    if (aFlag !== GSAutoLayoutAlignmentUnset)
        return aFlag;

    var content = [self tagContent],
        view = content.length ? content[0] : nil;

    if (![view respondsToSelector:aSelector])
        return GSAutoLayoutAlignmentUnset;

    var flag = [view performSelector:aSelector];

    if (flag === GSAutoLayoutAlignmentUnset)
        return GSAutoLayoutAlignmentUnset;

    return GSAutoLayoutAlignmentExpands(flag) ? flag : GSAutoLayoutAlignCenter;
}

- (int)gsAutoLayoutVAlignment
{
    return [self _alignmentFromContent:[super gsAutoLayoutVAlignment] usingSelector:@selector(gsAutoLayoutVAlignment)];
}

- (int)gsAutoLayoutHAlignment
{
    return [self _alignmentFromContent:[super gsAutoLayoutHAlignment] usingSelector:@selector(gsAutoLayoutHAlignment)];
}

@end
