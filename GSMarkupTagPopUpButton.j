/* -*-objc-*-
   GSMarkupTagPopUpButton.j - <popUpButton>

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * <popUpButton title="..." pullsDown="no" autoenablesItems="no"
 *              preferredEdge="minY|maxY|minX|maxX">
 *     <popUpButtonItem title="One" tag="1"/>
 *     <menuSeparator/>
 *     <popUpButtonItem title="Two" tag="2"/>
 * </popUpButton>
 *
 * Bound items:  itemsBinding="ctrl.arrangedObjects.name" (tags = primary key)
 *               valueBinding="other.selection.ctrl_id"   (selectedTag)
 *
 * Filtered items: itemsPredicate="kind == $kind" filterKeyPath="selection.kind"
 * filters the bound items with the value of filterKeyPath on the items'
 * controller (binding options PredicateFormat/Owner take precedence; they
 * are used for row-wise filtered popups in table views).
 */

@import <AppKit/CPPopUpButton.j>
@import "GSMarkupTagControl.j"
@import "GSMarkupTagPopUpButtonItem.j"

@implementation FSPopUpButton : CPPopUpButton
{
    CPString    _itemsPredicateTemplate @accessors(property=itemsPredicateTemplate);
    CPString    _itemsFilterKeyPath     @accessors(property=itemsFilterKeyPath);
    id          _selectedTagValue;
}

/* Grows or shrinks the item list to aCount items.  */
- (void)_consolidateItemArrayLengthTo:(int)aCount
{
    var current = [self numberOfItems];

    for (; current < aCount; current++)
        [self addItemWithTitle:@""];

    for (; current > aCount; current--)
        [self removeItemAtIndex:current - 1];
}

/* Kept for subclasses calling the old name.  */
- (void)_consolidateItemArrayLengthToArray:(CPArray)anArray
{
    [self _consolidateItemArrayLengthTo:anArray ? anArray.length : 0];
}

- (CPArray)_filteredSourceArray:(CPArray)aSourceArray options:(CPDictionary)someOptions controller:(id)aController
{
    var format = [someOptions objectForKey:@"PredicateFormat"] || _itemsPredicateTemplate;

    if (!format)
        return aSourceArray;

    var predicate = [CPPredicate predicateWithFormat:format],
        variable = /\$([a-zA-Z0-9_]+)/.exec(format);

    if (variable)
    {
        var owner = [someOptions objectForKey:@"Owner"],
            value = nil;

        if (owner)
            value = [owner isKindOfClass:[CPString class]] ? owner : [owner valueForKeyPath:variable[1]];
        else if (_itemsFilterKeyPath)
            value = [aController valueForKeyPath:_itemsFilterKeyPath];

        if (value === nil || value === undefined)
            return aSourceArray;

        var substitutions = {};
        substitutions[variable[1]] = value;
        predicate = [predicate predicateWithSubstitutionVariables:[CPDictionary dictionaryWithJSObject:substitutions]];
    }

    return [aSourceArray filteredArrayUsingPredicate:predicate];
}

/*!
    Sets the item titles.  When bound through itemArray, the titles and tags
    are read from the bound controller (see the "valueFace" option).
*/
- (void)setItemArray:(CPArray)anArray
{
    var info = [CPBinder infoForBinding:@"itemArray" forObject:self],
        titles = anArray || [],
        tags = nil;

    if (info)
    {
        var options = [info objectForKey:CPOptionsKey],
            controller = [info objectForKey:CPObservedObjectKey],
            keyPath = [info objectForKey:CPObservedKeyPathKey],
            titleKey = keyPath.substring(keyPath.lastIndexOf(".") + 1),
            valueKey = [options objectForKey:@"valueFace"];

        if (valueKey)
            valueKey = valueKey.substring(valueKey.lastIndexOf(".") + 1);

        var source = [self _filteredSourceArray:[controller arrangedObjects] options:options controller:controller];

        titles = [];
        tags = [];

        for (var i = 0, count = [source count]; i < count; i++)
        {
            var object = [source objectAtIndex:i];

            titles.push([object valueForKey:titleKey]);

            if (valueKey)
                tags.push([object valueForKey:valueKey]);
        }
    }

    [self _consolidateItemArrayLengthTo:titles.length];

    var items = [self itemArray];

    for (var i = 0; i < titles.length; i++)
    {
        var title = titles[i];

        [items[i] setTitle:(title === nil || title === undefined) ? @"" : String(title)];

        if (tags && valueKey)
            [items[i] setTag:tags[i]];
    }

    [self selectItemWithTag:_selectedTagValue];
}

- (void)selectItemWithTag:(id)aTag
{
    _selectedTagValue = aTag;
    [super selectItemWithTag:aTag];
}

- (id)selectedTag
{
    return [[self selectedItem] tag];
}

- (void)setSelectedTag:(id)aTag
{
    [self selectItemWithTag:aTag];
}

@end


@implementation GSMarkupTagPopUpButton : GSMarkupTagControl

+ (CPString)tagName
{
    return @"popUpButton";
}

+ (Class)platformObjectClass
{
    return [FSPopUpButton class];
}

+ (CPArray)localizableAttributes
{
    return [@"title", @"toolTip"];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"pullsDown",        GSMarkupBoolAttribute,      @selector(setPullsDown:)),
        GSAttr(@"itemsPredicate",   GSMarkupStringAttribute,    @selector(setItemsPredicateTemplate:)),
        GSAttr(@"filterKeyPath",    GSMarkupStringAttribute,    @selector(setItemsFilterKeyPath:)),
        GSAttr(@"preferredEdge",    GSMarkupEnumAttribute,      @selector(setPreferredEdge:), {
            "minX": GSConstant("CPMinXEdge"), "maxX": GSConstant("CPMaxXEdge"),
            "minY": GSConstant("CPMinYEdge"), "maxY": GSConstant("CPMaxYEdge") }),
        GSAttr(@"autoenablesItems", GSMarkupBoolAttribute,      function(aPopUp, aFlag)
        {
            if ([aPopUp respondsToSelector:@selector(setAutoenablesItems:)])
                [aPopUp setAutoenablesItems:aFlag];
            else
                [[aPopUp menu] setAutoenablesItems:aFlag];
        })
    ]);
}

- (id)initPlatformObject:(id)aPlatformObject
{
    aPlatformObject = [super initPlatformObject:aPlatformObject];

    [aPlatformObject setBezelStyle:CPRoundedBezelStyle];

    var title = [self localizedStringValueForAttribute:@"title"];

    if (title !== nil)
        [aPlatformObject setTitle:title];

    var items = [self tagContent];

    for (var i = 0; i < items.length; i++)
    {
        var item = items[i];

        if ([item isKindOfClass:[GSMarkupTagMenuSeparator class]])
        {
            [[aPlatformObject menu] addItem:[CPMenuItem separatorItem]];
            [item setPlatformObject:[aPlatformObject lastItem]];
            continue;
        }

        [aPlatformObject addItemWithTitle:[item localizedStringValueForAttribute:@"title"] || @""];
        [item adoptPlatformObject:[aPlatformObject lastItem]];
    }

    return aPlatformObject;
}

@end
