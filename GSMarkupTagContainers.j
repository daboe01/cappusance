/* -*-objc-*-
   GSMarkupTagContainers.j - container tags: <tabView>, <tabViewItem>,
   <collectionView>, <buttonBar>, <stackView>, <visualEffectView>, <popover>

   Author: Daniel Boehringer

   This library is free software; you can redistribute it and/or
   modify it under the terms of the GNU Library General Public
   License as published by the Free Software Foundation; either
   version 2 of the License, or (at your option) any later version.
*/

@import "GSMarkupTagControl.j"
@import "GSMarkupTagMenuItem.j"

#pragma mark - Tab view

/*
 * <tabView type="topBezel|bottomBezel|leftBezel|rightBezel|noTabsBezel|noTabsLine|noTabsNoBorder"
 *          selectedIndex="0" delegate="#CPOwner">
 *     <tabViewItem title="General" identifier="general" image="...">
 *         <vbox> ... </vbox>
 *     </tabViewItem>
 * </tabView>
 */
@implementation GSMarkupTagTabViewItem : GSMarkupTagObject

+ (CPString)tagName
{
    return @"tabViewItem";
}

+ (Class)platformObjectClass
{
    return [CPTabViewItem class];
}

+ (CPArray)localizableAttributes
{
    return [@"title"];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"image", GSMarkupImageAttribute, @selector(setImage:))
    ]);
}

- (CPString)title
{
    return [self localizedStringValueForAttribute:@"title"];
}

- (id)initPlatformObject:(id)anItem
{
    anItem = [anItem initWithIdentifier:[_attributes objectForKey:@"identifier"] || [_attributes objectForKey:@"title"]];

    [anItem setLabel:[self title] || @""];

    var content = [self tagContent],
        view = content.length ? [content[0] platformObject] : nil;

    if ([view isKindOfClass:[CPView class]])
        [anItem setView:view];

    return anItem;
}

@end


@implementation GSMarkupTagTabView : GSMarkupTagView

+ (CPString)tagName
{
    return @"tabView";
}

+ (Class)platformObjectClass
{
    return [CPTabView class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"font", GSMarkupFontAttribute, @selector(setFont:))
    ]);
}

/* Kept for subclasses.  */
- (int)type
{
    var type = [self enumValueForAttribute:@"type" values:{
        "topBezel": GSConstant("CPTopTabsBezelBorder"),
        "bottomBezel": GSConstant("CPBottomTabsBezelBorder"),
        "leftBezel": GSConstant("CPLeftTabsBezelBorder"),
        "rightBezel": GSConstant("CPRightTabsBezelBorder"),
        "noTabsBezel": GSConstant("CPNoTabsBezelBorder"),
        "noTabsLine": GSConstant("CPNoTabsLineBorder"),
        "noTabsNoBorder": GSConstant("CPNoTabsNoBorder") }];

    return (type === nil || type === undefined) ? CPNoTabsBezelBorder : type;
}

- (id)initPlatformObject:(id)aTabView
{
    aTabView = [super initPlatformObject:aTabView];

    [aTabView setTabViewType:[self type]];

    /* Private, but the default bezel looks wrong in Cappusance layouts.  */
    if (aTabView._box && [aTabView._box respondsToSelector:@selector(setBorderType:)])
        [aTabView._box setBorderType:CPLineBorder];

    var items = [self tagContent];

    for (var i = 0; i < items.length; i++)
    {
        var item = [items[i] platformObject];

        if ([item isKindOfClass:[CPTabViewItem class]])
            [aTabView addTabViewItem:item];
    }

    var selectedIndex = parseInt([_attributes objectForKey:@"selectedIndex"], 10);

    if (!isNaN(selectedIndex) && selectedIndex >= 0 && selectedIndex < [aTabView numberOfTabViewItems])
        [aTabView selectTabViewItemAtIndex:selectedIndex];

    return aTabView;
}

@end


#pragma mark - Collection view

/* Lets valueBinding set the content.  */
@implementation CPCollectionView (KVB)

- (void)setObjectValue:(CPArray)anArray
{
    [self setContent:anArray];
}

- (CPArray)value
{
    return [self content];
}

- (void)setValue:(CPArray)anArray
{
    [self setObjectValue:anArray];
}

@end


/*
 * <collectionView selectable="yes" emptySelectionAllowed="no"
 *                 multipleSelectionAllowed="yes" maxRows="0" maxColumns="0"
 *                 itemWidth="100" itemHeight="80" (or min/maxItemWidth/Height)
 *                 verticalMargin="5" itemsClassName="MyCollectionViewItem"
 *                 valueBinding="ctrl.arrangedObjects">
 *     <view .../>    optional prototype view
 * </collectionView>
 */
@implementation GSMarkupTagCollectionView : GSMarkupTagView

+ (CPString)tagName
{
    return @"collectionView";
}

+ (Class)platformObjectClass
{
    return [CPCollectionView class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"selectable",               GSMarkupBoolAttribute,  @selector(setSelectable:)),
        GSAttr(@"emptySelectionAllowed",    GSMarkupBoolAttribute,  @selector(setAllowsEmptySelection:)),
        GSAttr(@"multipleSelectionAllowed", GSMarkupBoolAttribute,  @selector(setAllowsMultipleSelection:)),
        GSAttr(@"maxRows",                  GSMarkupIntAttribute,   @selector(setMaxNumberOfRows:)),
        GSAttr(@"maxColumns",               GSMarkupIntAttribute,   @selector(setMaxNumberOfColumns:)),
        GSAttr(@"verticalMargin",           GSMarkupFloatAttribute, @selector(setVerticalMargin:))
    ]);
}

- (id)initPlatformObject:(id)aCollectionView
{
    aCollectionView = [super initPlatformObject:aCollectionView];

    /* Legacy defaults: not selectable, no empty selection, multiple selection.  */
    [aCollectionView setSelectable:NO];
    [aCollectionView setAllowsEmptySelection:NO];
    [aCollectionView setAllowsMultipleSelection:YES];

    var itemWidth = [self intValueForAttribute:@"itemWidth"],
        itemHeight = [self intValueForAttribute:@"itemHeight"],
        minWidth = [self intValueForAttribute:@"minItemWidth"],
        minHeight = [self intValueForAttribute:@"minItemHeight"],
        maxWidth = [self intValueForAttribute:@"maxItemWidth"],
        maxHeight = [self intValueForAttribute:@"maxItemHeight"];

    if (itemWidth && itemHeight)
    {
        [aCollectionView setMinItemSize:CGSizeMake(itemWidth, itemHeight)];
        [aCollectionView setMaxItemSize:CGSizeMake(itemWidth, itemHeight)];
    }

    if (minWidth && minHeight)
        [aCollectionView setMinItemSize:CGSizeMake(minWidth, minHeight)];

    if (maxWidth && maxHeight)
        [aCollectionView setMaxItemSize:CGSizeMake(maxWidth, maxHeight)];

    var prototypeClass = CPClassFromString([self stringValueForAttribute:@"itemsClassName"]) || [CPCollectionViewItem class],
        prototype = [[prototypeClass alloc] init],
        content = [self tagContent],
        prototypeView = content.length ? [content[0] platformObject] : nil;

    if ([prototypeView isKindOfClass:[CPView class]])
        [prototype setView:prototypeView];

    [aCollectionView setItemPrototype:prototype];

    return aCollectionView;
}

- (id)postInitPlatformObject:(id)aCollectionView
{
    aCollectionView = [super postInitPlatformObject:aCollectionView];
    [aCollectionView tile];

    return aCollectionView;
}

@end


#pragma mark - Button bar

@implementation CPButtonBar (RenaissanceAdditions)

/* target="#controller" on <buttonBar> targets all its buttons.  */
- (void)setTarget:(id)aTarget
{
    [[self buttons] makeObjectsPerformSelector:@selector(setTarget:) withObject:aTarget];
}

@end


/*
 * <buttonBar plusButtonAction="add:" minusButtonAction="remove:"
 *            target="#CPOwner.controller" resizable="no" actionsButton="yes">
 *     <menuItem title="Duplicate" action="duplicate:" enabledBinding="ctrl.hasSelection"/>
 * </buttonBar>
 */
@implementation GSMarkupTagButtonBar : GSMarkupTagView

+ (CPString)tagName
{
    return @"buttonBar";
}

+ (Class)platformObjectClass
{
    return [CPButtonBar class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"resizable",                    GSMarkupBoolAttribute, @selector(setHasResizeControl:)),
        GSAttr(@"resizeControlIsLeftAligned",   GSMarkupBoolAttribute, @selector(setResizeControlIsLeftAligned:))
    ]);
}

- (id)initPlatformObject:(id)aButtonBar
{
    [self setDefaultValue:@"24" forAttribute:@"height"];

    aButtonBar = [super initPlatformObject:aButtonBar];

    [aButtonBar setHasResizeControl:NO];

    var buttons = [],
        plusAction = [self stringValueForAttribute:@"plusButtonAction"],
        minusAction = [self stringValueForAttribute:@"minusButtonAction"];

    if (plusAction)
    {
        var plusButton = [CPButtonBar plusButton];
        [plusButton setAction:CPSelectorFromString(plusAction)];
        buttons.push(plusButton);
    }

    if (minusAction)
    {
        var minusButton = [CPButtonBar minusButton];
        [minusButton setAction:CPSelectorFromString(minusAction)];
        buttons.push(minusButton);
    }

    if ([self boolValueForAttribute:@"actionsButton"] === 1)
    {
        var actionButton = [CPButtonBar actionPopupButton],
            items = [self tagContent];

        buttons.push(actionButton);

        for (var i = 0; i < items.length; i++)
        {
            [actionButton addItemWithTitle:[items[i] localizedStringValueForAttribute:@"title"] || @""];

            if ([items[i] respondsToSelector:@selector(adoptPlatformObject:)])
                [items[i] adoptPlatformObject:[actionButton lastItem]];
        }
    }

    [aButtonBar setButtons:buttons];

    return aButtonBar;
}

@end


#pragma mark - Stack view

/*
 * <stackView orientation="horizontal|vertical" spacing="8" edgeInsets="4 8 4 8"
 *            alignment="leading|centerX|centerY|trailing|top|bottom|left|right"
 *            distribution="gravityAreas|fill|fillEqually|fillProportionally|equalSpacing|equalCentering"
 *            detachesHiddenViews="yes">
 *     <button title="A" gravity="leading|center|trailing"/>
 * </stackView>
 *
 * Without a gravity attribute children are added as arranged subviews.
 */
@implementation GSMarkupTagStackView : GSMarkupTagView

+ (CPString)tagName
{
    return @"stackView";
}

+ (Class)platformObjectClass
{
    return [CPStackView class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"orientation",          GSMarkupEnumAttribute,  @selector(setOrientation:), {
            "horizontal": GSConstant("CPUserInterfaceLayoutOrientationHorizontal"),
            "vertical": GSConstant("CPUserInterfaceLayoutOrientationVertical") }),
        GSAttr(@"alignment",            GSMarkupEnumAttribute,  @selector(setAlignment:), {
            "leading": GSConstant("CPLayoutAttributeLeading"), "trailing": GSConstant("CPLayoutAttributeTrailing"),
            "left": GSConstant("CPLayoutAttributeLeft"), "right": GSConstant("CPLayoutAttributeRight"),
            "top": GSConstant("CPLayoutAttributeTop"), "bottom": GSConstant("CPLayoutAttributeBottom"),
            "centerX": GSConstant("CPLayoutAttributeCenterX"), "centerY": GSConstant("CPLayoutAttributeCenterY") }),
        GSAttr(@"distribution",         GSMarkupEnumAttribute,  @selector(setDistribution:), {
            "gravityAreas": GSConstant("CPStackViewDistributionGravityAreas"),
            "fill": GSConstant("CPStackViewDistributionFill"),
            "fillEqually": GSConstant("CPStackViewDistributionFillEqually"),
            "fillProportionally": GSConstant("CPStackViewDistributionFillProportionally"),
            "equalSpacing": GSConstant("CPStackViewDistributionEqualSpacing"),
            "equalCentering": GSConstant("CPStackViewDistributionEqualCentering") }),
        GSAttr(@"spacing",              GSMarkupFloatAttribute, @selector(setSpacing:)),
        GSAttr(@"edgeInsets",           GSMarkupInsetAttribute, @selector(setEdgeInsets:)),
        GSAttr(@"detachesHiddenViews",  GSMarkupBoolAttribute,  @selector(setDetachesHiddenViews:))
    ]);
}

- (id)postInitPlatformObject:(id)aStackView
{
    var gravities = {
            "leading": GSConstant("CPStackViewGravityLeading"),
            "top": GSConstant("CPStackViewGravityTop", "CPStackViewGravityLeading"),
            "center": GSConstant("CPStackViewGravityCenter"),
            "trailing": GSConstant("CPStackViewGravityTrailing"),
            "bottom": GSConstant("CPStackViewGravityBottom", "CPStackViewGravityTrailing")
        },
        content = [self tagContent];

    for (var i = 0; i < content.length; i++)
    {
        var view = [content[i] platformObject],
            gravity = [[content[i] attributes] objectForKey:@"gravity"];

        if (![view isKindOfClass:[CPView class]])
            continue;

        if (gravity && gravities[gravity] !== undefined)
            [aStackView addView:view inGravity:gravities[gravity]];
        else
            [aStackView addArrangedSubview:view];

        var spacingAfter = parseFloat([[content[i] attributes] objectForKey:@"spacingAfter"]);

        if (!isNaN(spacingAfter))
            [aStackView setCustomSpacing:spacingAfter afterView:view];
    }

    return [super postInitPlatformObject:aStackView];
}

@end


#pragma mark - Visual effect view

/*
 * <visualEffectView state="active|inactive|followsWindowActiveState">
 *     <vbox> ... </vbox>          the content fills the view
 * </visualEffectView>
 */
@implementation GSMarkupTagVisualEffectView : GSMarkupTagView

+ (CPString)tagName
{
    return @"visualEffectView";
}

+ (Class)platformObjectClass
{
    return [CPVisualEffectView class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"state", GSMarkupEnumAttribute, @selector(setState:), {
            "active": GSConstant("CPVisualEffectStateActive"),
            "inactive": GSConstant("CPVisualEffectStateInactive"),
            "followsWindowActiveState": GSConstant("CPVisualEffectStateFollowsWindowActiveState") })
    ]);
}

- (id)initPlatformObject:(id)aView
{
    aView = [super initPlatformObject:aView];

    var content = [self tagContent],
        contentView = content.length ? [content[0] platformObject] : nil;

    if ([contentView isKindOfClass:[CPView class]])
    {
        [aView setFrameSize:[contentView frameSize]];
        [contentView setFrameOrigin:CGPointMakeZero()];
        [contentView setAutoresizingMask:CPViewWidthSizable | CPViewHeightSizable];
        [aView addSubview:contentView];
    }

    return aView;
}

/* Behave like the content in boxes.  */
- (int)gsAutoLayoutHAlignment
{
    var flag = [super gsAutoLayoutHAlignment],
        content = [self tagContent];

    return (flag === GSAutoLayoutAlignmentUnset && content.length && [content[0] respondsToSelector:@selector(gsAutoLayoutHAlignment)]) ? [content[0] gsAutoLayoutHAlignment] : flag;
}

- (int)gsAutoLayoutVAlignment
{
    var flag = [super gsAutoLayoutVAlignment],
        content = [self tagContent];

    return (flag === GSAutoLayoutAlignmentUnset && content.length && [content[0] respondsToSelector:@selector(gsAutoLayoutVAlignment)]) ? [content[0] gsAutoLayoutVAlignment] : flag;
}

@end


#pragma mark - Popover

@implementation CPPopover (GSMarkupAdditions)

/*! Shows the popover below aView.  */
- (void)showRelativeToView:(CPView)aView
{
    [self showRelativeToRect:nil ofView:aView preferredEdge:GSConstant("CPMaxYEdge") || 3];
}

/*! Action method: shows the popover relative to the sender, or closes it.  */
- (void)togglePopover:(id)aSender
{
    if ([self isShown])
        [self close];
    else if ([aSender isKindOfClass:[CPView class]])
        [self showRelativeToView:aSender];
}

@end


/*
 * <popover id="info" behavior="transient|semitransient|applicationDefined"
 *          animates="yes" delegate="#CPOwner">
 *     <vbox> ... </vbox>
 * </popover>
 *
 * Show it from code with [popover showRelativeToView:aView], or from a
 * button: <control source="#button" target="#info" action="togglePopover:"/>
 */
@implementation GSMarkupTagPopover : GSMarkupTagObject

+ (CPString)tagName
{
    return @"popover";
}

+ (Class)platformObjectClass
{
    return [CPPopover class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"animates", GSMarkupBoolAttribute, @selector(setAnimates:)),
        GSAttr(@"behavior", GSMarkupEnumAttribute, @selector(setBehavior:), {
            "applicationDefined": GSConstant("CPPopoverBehaviorApplicationDefined"),
            "transient": GSConstant("CPPopoverBehaviorTransient"),
            "semitransient": GSConstant("CPPopoverBehaviorSemitransient") })
    ]);
}

- (id)initPlatformObject:(id)aPopover
{
    aPopover = [aPopover init];

    var content = [self tagContent],
        view = content.length ? [content[0] platformObject] : nil;

    if ([view isKindOfClass:[CPView class]])
    {
        var controller = [[CPViewController alloc] init];

        [controller setView:view];
        [aPopover setContentViewController:controller];
        [aPopover setContentSize:[view frameSize]];
    }

    return aPopover;
}

@end
