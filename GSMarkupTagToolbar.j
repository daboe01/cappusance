/* -*-objc-*-
   GSMarkupTagToolbar.j - <toolbar>, <toolbarItem>, <toolbarSpace>,
   <toolbarFlexibleSpace>, <toolbarSeparator>

   Author: Daniel Boehringer

   This library is free software; you can redistribute it and/or
   modify it under the terms of the GNU Library General Public
   License as published by the Free Software Foundation; either
   version 2 of the License, or (at your option) any later version.
*/

/*
 * <window ...>
 *     <toolbar identifier="main" displayMode="iconAndLabel|iconOnly|labelOnly"
 *              sizeMode="regular|small" visible="yes">
 *         <toolbarItem identifier="save" label="Save" image="save.png"
 *                      action="save:" target="#CPOwner" toolTip="Save"/>
 *         <toolbarFlexibleSpace/>
 *         <toolbarItem identifier="search" label="Search" minSize="120 25" maxSize="300 25">
 *             <searchField/>
 *         </toolbarItem>
 *     </toolbar>
 *     <vbox> ... </vbox>
 * </window>
 *
 * The window tag attaches the toolbar; the items appear in markup order.
 */

@import "GSMarkupTagObjectAdditions.j"

/* Serves the items declared in markup to CPToolbar.  */
@implementation GSMarkupToolbarDelegate : CPObject
{
    CPArray             _identifiers;
    CPMutableDictionary _items;
}

- (id)initWithItems:(CPArray)someItems identifiers:(CPArray)someIdentifiers
{
    self = [super init];

    if (self)
    {
        _identifiers = someIdentifiers;
        _items = [CPMutableDictionary dictionary];

        for (var i = 0; i < someItems.length; i++)
            [_items setObject:someItems[i] forKey:[someItems[i] itemIdentifier]];
    }

    return self;
}

- (CPArray)toolbarAllowedItemIdentifiers:(CPToolbar)aToolbar
{
    return _identifiers;
}

- (CPArray)toolbarDefaultItemIdentifiers:(CPToolbar)aToolbar
{
    return _identifiers;
}

- (CPToolbarItem)toolbar:(CPToolbar)aToolbar itemForItemIdentifier:(CPString)anIdentifier willBeInsertedIntoToolbar:(BOOL)aFlag
{
    return [_items objectForKey:anIdentifier] || [[CPToolbarItem alloc] initWithItemIdentifier:anIdentifier];
}

@end


@implementation GSMarkupTagToolbar : GSMarkupTagObject

+ (CPString)tagName
{
    return @"toolbar";
}

+ (Class)platformObjectClass
{
    return [CPToolbar class];
}

- (BOOL)isToolbarTag
{
    return YES;
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"displayMode",  GSMarkupEnumAttribute,  @selector(setDisplayMode:), {
            "default": GSConstant("CPToolbarDisplayModeDefault"),
            "iconAndLabel": GSConstant("CPToolbarDisplayModeIconAndLabel"),
            "iconOnly": GSConstant("CPToolbarDisplayModeIconOnly"),
            "labelOnly": GSConstant("CPToolbarDisplayModeLabelOnly") }),
        GSAttr(@"sizeMode",     GSMarkupEnumAttribute,  @selector(setSizeMode:), {
            "default": GSConstant("CPToolbarSizeModeDefault"),
            "regular": GSConstant("CPToolbarSizeModeRegular"),
            "small": GSConstant("CPToolbarSizeModeSmall") }),
        GSAttr(@"visible",      GSMarkupBoolAttribute,  @selector(setVisible:))
    ]);
}

- (id)initPlatformObject:(id)aToolbar
{
    aToolbar = [aToolbar initWithIdentifier:[_attributes objectForKey:@"identifier"] || [_attributes objectForKey:@"id"] || @"GSMarkupToolbar"];

    var items = [],
        identifiers = [],
        content = [self tagContent];

    for (var i = 0; i < content.length; i++)
    {
        var tag = content[i];

        if ([tag respondsToSelector:@selector(standardItemIdentifier)])
        {
            var identifier = [tag standardItemIdentifier];

            if (identifier)
                identifiers.push(identifier);

            continue;
        }

        var item = [tag platformObject];

        if ([item isKindOfClass:[CPToolbarItem class]])
        {
            items.push(item);
            identifiers.push([item itemIdentifier]);
        }
    }

    var delegate = [[GSMarkupToolbarDelegate alloc] initWithItems:items identifiers:identifiers];

    /* CPToolbar does not retain its delegate strongly in every version.  */
    aToolbar._gsMarkupDelegate = delegate;
    [aToolbar setDelegate:delegate];

    return aToolbar;
}

@end


@implementation GSMarkupTagToolbarItem : GSMarkupTagObject

+ (CPString)tagName
{
    return @"toolbarItem";
}

+ (Class)platformObjectClass
{
    return [CPToolbarItem class];
}

+ (CPArray)localizableAttributes
{
    return [@"label", @"paletteLabel", @"toolTip"];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"label",                GSMarkupLocalizedAttribute, @selector(setLabel:)),
        GSAttr(@"paletteLabel",         GSMarkupLocalizedAttribute, @selector(setPaletteLabel:)),
        GSAttr(@"toolTip",              GSMarkupLocalizedAttribute, @selector(setToolTip:)),
        GSAttr(@"image",                GSMarkupImageAttribute,     @selector(setImage:)),
        GSAttr(@"alternateImage",       GSMarkupImageAttribute,     @selector(setAlternateImage:)),
        GSAttr(@"action",               GSMarkupSelectorAttribute,  @selector(setAction:)),
        GSAttr(@"tag",                  GSMarkupIntAttribute,       @selector(setTag:)),
        GSAttr(@"enabled",              GSMarkupBoolAttribute,      @selector(setEnabled:)),
        GSAttr(@"autovalidates",        GSMarkupBoolAttribute,      @selector(setAutovalidates:)),
        GSAttr(@"visibilityPriority",   GSMarkupIntAttribute,       @selector(setVisibilityPriority:)),
        GSAttr(@"minSize",              GSMarkupSizeAttribute,      @selector(setMinSize:)),
        GSAttr(@"maxSize",              GSMarkupSizeAttribute,      @selector(setMaxSize:))
    ]);
}

- (id)initPlatformObject:(id)anItem
{
    var identifier = [_attributes objectForKey:@"identifier"] || [_attributes objectForKey:@"id"] || [_attributes objectForKey:@"label"];

    anItem = [anItem initWithItemIdentifier:identifier];

    var content = [self tagContent],
        view = content.length ? [content[0] platformObject] : nil;

    if ([view isKindOfClass:[CPView class]])
    {
        [anItem setView:view];

        if ([_attributes objectForKey:@"minSize"] === nil)
            [anItem setMinSize:[view frameSize]];

        if ([_attributes objectForKey:@"maxSize"] === nil)
            [anItem setMaxSize:[view frameSize]];
    }

    return anItem;
}

@end


@implementation GSMarkupTagToolbarSpace : GSMarkupTagObject

+ (CPString)tagName
{
    return @"toolbarSpace";
}

- (CPString)standardItemIdentifier
{
    return GSConstant("CPToolbarSpaceItemIdentifier");
}

- (id)allocPlatformObject
{
    return nil;
}

@end

@implementation GSMarkupTagToolbarFlexibleSpace : GSMarkupTagToolbarSpace

+ (CPString)tagName
{
    return @"toolbarFlexibleSpace";
}

- (CPString)standardItemIdentifier
{
    return GSConstant("CPToolbarFlexibleSpaceItemIdentifier");
}

@end

@implementation GSMarkupTagToolbarSeparator : GSMarkupTagToolbarSpace

+ (CPString)tagName
{
    return @"toolbarSeparator";
}

- (CPString)standardItemIdentifier
{
    return GSConstant("CPToolbarSeparatorItemIdentifier");
}

@end
