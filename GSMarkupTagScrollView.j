/* -*-objc-*-
   GSMarkupTagScrollView.j - <scrollView>

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * <scrollView hasHorizontalScroller="no" hasVerticalScroller="yes"
 *             autohidesScrollers="yes" borderType="none|line|bezel|groove"
 *             scrollerStyle="legacy|overlay" scrollerKnobStyle="default|dark|light">
 *     <tableView .../>
 * </scrollView>
 *
 * Scrollers are shown unless disabled.  Without a horizontal scroller the
 * document view tracks the width of the scroll view.
 */

@import "GSMarkupTagView.j"

@implementation GSMarkupTagScrollView : GSMarkupTagView

+ (CPString)tagName
{
    return @"scrollView";
}

+ (Class)platformObjectClass
{
    return [CPScrollView class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"autohidesScrollers",   GSMarkupBoolAttribute,  @selector(setAutohidesScrollers:)),
        GSAttr(@"scrollerStyle",        GSMarkupEnumAttribute,  @selector(setScrollerStyle:), {
            "legacy": GSConstant("CPScrollerStyleLegacy"), "overlay": GSConstant("CPScrollerStyleOverlay") }),
        GSAttr(@"scrollerKnobStyle",    GSMarkupEnumAttribute,  @selector(setScrollerKnobStyle:), {
            "default": GSConstant("CPScrollerKnobStyleDefault"), "dark": GSConstant("CPScrollerKnobStyleDark"),
            "light": GSConstant("CPScrollerKnobStyleLight") }),
        GSAttr(@"lineScroll",           GSMarkupFloatAttribute, @selector(setLineScroll:)),
        GSAttr(@"pageScroll",           GSMarkupFloatAttribute, @selector(setPageScroll:))
    ]);
}

- (id)initPlatformObject:(id)aPlatformObject
{
    aPlatformObject = [aPlatformObject initWithFrame:[self _initialFrame]];

    [aPlatformObject setHasHorizontalScroller:[self boolValueForAttribute:@"hasHorizontalScroller"] !== 0];
    [aPlatformObject setHasVerticalScroller:[self boolValueForAttribute:@"hasVerticalScroller"] !== 0];

    var borderType = [self enumValueForAttribute:@"borderType" values:{
            "none": CPNoBorder, "line": CPLineBorder, "bezel": CPBezelBorder, "groove": CPGrooveBorder }];

    [aPlatformObject setBorderType:(borderType === nil || borderType === undefined) ? CPNoBorder : borderType];

    var content = [self tagContent],
        documentView = content.length ? [content[0] platformObject] : nil;

    if ([documentView isKindOfClass:[CPView class]])
    {
        [aPlatformObject setDocumentView:documentView];

        var mask = CPViewNotSizable;

        if (![aPlatformObject hasHorizontalScroller])
        {
            mask |= CPViewWidthSizable;

            var frame = [documentView frame];
            frame.size.width = [[aPlatformObject contentView] frameSize].width;
            [documentView setFrame:frame];
        }

        [documentView setAutoresizingMask:mask];
    }

    return aPlatformObject;
}

- (id)postInitPlatformObject:(id)aPlatformObject
{
    aPlatformObject = [super postInitPlatformObject:aPlatformObject];

    var documentView = [aPlatformObject documentView];

    if ([documentView isKindOfClass:[CPTextView class]])
    {
        var contentFrame = [[aPlatformObject contentView] frame];

        [documentView setFrame:contentFrame];
        [documentView setAutoresizingMask:CPViewWidthSizable | CPViewHeightSizable];

        GSPerformIfResponds(documentView, @selector(setHorizontallyResizable:), NO);
        GSPerformIfResponds(documentView, @selector(setVerticallyResizable:), YES);
        GSPerformIfResponds(documentView, @selector(setMinSize:), CGSizeMake(0, 0));
        GSPerformIfResponds(documentView, @selector(setMaxSize:), CGSizeMake(1e7, 1e7));

        var container = [documentView respondsToSelector:@selector(textContainer)] ? [documentView textContainer] : nil;

        GSPerformIfResponds(container, @selector(setContainerSize:), CGSizeMake(contentFrame.size.width, 1e7));
        GSPerformIfResponds(container, @selector(setWidthTracksTextView:), YES);
    }

    var width = parseFloat([_attributes objectForKey:@"width"]);

    if (width > 0)
    {
        var frame = [[aPlatformObject contentView] frame];
        frame.size.width = width;
        [[aPlatformObject contentView] setFrame:frame];
    }

    return aPlatformObject;
}

@end
