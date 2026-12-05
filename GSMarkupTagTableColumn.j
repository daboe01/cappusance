/* -*-objc-*-
   GSMarkupTagTableColumn.j - <tableColumn>

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * <tableColumn identifier="name" title="Name" keyPath="person.name"
 *              width="120" minWidth="40" maxWidth="400" editable="yes"
 *              resizable="yes" hidden="no" headerAlignment="center"
 *              headerToolTip="..." sortKey="name" sortAscending="yes"
 *              dataViewClass="MyCellView"/>
 *
 * With valueBinding on the table, each column is bound to
 * arrangedObjects.<keyPath or identifier>.
 */

@import "GSMarkupTagObjectAdditions.j"
@import "GSMarkupTagControl.j"

@implementation GSMarkupTagTableColumn : GSMarkupTagObject

+ (CPString)tagName
{
    return @"tableColumn";
}

+ (Class)platformObjectClass
{
    return [FSTableColumn class];
}

+ (CPArray)localizableAttributes
{
    return [@"title", @"headerToolTip"];
}

+ (CPArray)attributeSpecs
{
    GSControlValueTables();

    return [super attributeSpecs].concat([
        GSAttr(@"editable",         GSMarkupBoolAttribute,      @selector(setEditable:)),
        GSAttr(@"minWidth",         GSMarkupFloatAttribute,     @selector(setMinWidth:)),
        GSAttr(@"maxWidth",         GSMarkupFloatAttribute,     @selector(setMaxWidth:)),
        GSAttr(@"width",            GSMarkupFloatAttribute,     @selector(setWidth:)),
        GSAttr(@"hidden",           GSMarkupBoolAttribute,      @selector(setHidden:)),
        GSAttr(@"headerToolTip",    GSMarkupLocalizedAttribute, @selector(setHeaderToolTip:)),
        GSAttr(@"resizable",        GSMarkupBoolAttribute,      function(aColumn, aFlag)
        {
            if ([aColumn respondsToSelector:@selector(setResizingMask:)])
                [aColumn setResizingMask:aFlag ? (CPTableColumnAutoresizingMask | CPTableColumnUserResizingMask) : CPTableColumnNoResizing];
            else
                GSPerformIfResponds(aColumn, @selector(setResizable:), aFlag);
        }),
        GSAttr(@"headerAlignment",  GSMarkupEnumAttribute,      function(aColumn, anAlignment)
        {
            GSPerformIfResponds([aColumn headerView], @selector(setAlignment:), anAlignment);
        }, GSTextAlignmentValues)
    ]);
}

/* Outline views need the standard column class (see GSMarkupTagOutlineView).  */
- (id)allocPlatformObject
{
    return self._gsUsesPlainColumn ? [CPTableColumn alloc] : [super allocPlatformObject];
}

- (id)initPlatformObject:(id)aPlatformObject
{
    var identifier = [_attributes objectForKey:@"identifier"];

    if (identifier)
        aPlatformObject = [aPlatformObject initWithIdentifier:identifier];
    else
    {
        CPLog.warn("<tableColumn> without identifier");
        aPlatformObject = [aPlatformObject init];
    }

    var title = [self localizedStringValueForAttribute:@"title"];

    if (title !== nil)
        [[aPlatformObject headerView] setStringValue:title];

    var sortKey = [_attributes objectForKey:@"sortKey"];

    if (sortKey)
        [aPlatformObject setSortDescriptorPrototype:[CPSortDescriptor sortDescriptorWithKey:sortKey
                                                                                  ascending:[self boolValueForAttribute:@"sortAscending"] !== 0]];

    var dataViewClass = CPClassFromString([_attributes objectForKey:@"dataViewClass"]);

    if (dataViewClass)
        [aPlatformObject setDataView:[[dataViewClass alloc] initWithFrame:CGRectMakeZero()]];

    return aPlatformObject;
}

@end


/*
 * A table column whose data views read and write their values through the
 * column's bindings (supports popup buttons bound by tag, and undo through
 * FSArrayController).
 */
@implementation FSTableColumn : CPTableColumn

- (void)setDataView:(CPView)aView
{
    [super setDataView:aView];

    var tableView = [self tableView];

    if ([tableView respondsToSelector:@selector(_reloadDataViews)])
        [tableView _reloadDataViews];
}

- (id)_valueForBindingInfo:(CPDictionary)anInfo row:(unsigned)aRow
{
    var destination = [anInfo objectForKey:CPObservedObjectKey],
        keyPath = [anInfo objectForKey:CPObservedKeyPathKey],
        dotIndex = keyPath.lastIndexOf(".");

    if (dotIndex === -1)
        return [[destination valueForKeyPath:keyPath] objectAtIndex:aRow];

    /* Avoid computing the value for every row: get the array, then the
     * single object.  */
    var firstValue = [destination valueForKeyPath:keyPath.substring(0, dotIndex)],
        secondPart = keyPath.substring(dotIndex + 1);

    if ([firstValue isKindOfClass:[CPArray class]])
        return aRow < [firstValue count] ? [[firstValue objectAtIndex:aRow] valueForKeyPath:secondPart] : nil;

    return [[firstValue valueForKeyPath:secondPart] objectAtIndex:aRow];
}

- (void)_prepareDataView:(CPView)aDataView forRow:(unsigned)aRow
{
    var bindings = [CPBinder allBindingsForObject:self],
        keys = [bindings allKeys];

    for (var i = 0; i < keys.length; i++)
    {
        var binding = [bindings objectForKey:keys[i]],
            info = binding._info,
            value = [binding transformValue:[self _valueForBindingInfo:info row:aRow] withOptions:[info objectForKey:CPOptionsKey]];

        if ([aDataView isKindOfClass:[CPPopUpButton class]])
            [aDataView setSelectedTag:value];
        else
            [aDataView setObjectValue:value];
    }
}

- (void)_reverseSetDataView:(CPView)aDataView forRow:(unsigned)aRow
{
    var bindings = [CPBinder allBindingsForObject:self],
        keys = [bindings allKeys],
        viewValue = [aDataView valueForKey:[aDataView isKindOfClass:[CPPopUpButton class]] ? @"selectedTag" : @"objectValue"];

    for (var i = 0; i < keys.length; i++)
    {
        var binding = [bindings objectForKey:keys[i]],
            info = binding._info,
            destination = [info objectForKey:CPObservedObjectKey],
            keyPath = [info objectForKey:CPObservedKeyPathKey],
            newValue = [binding reverseTransformValue:viewValue withOptions:[info objectForKey:CPOptionsKey]],
            dotIndex = keyPath.lastIndexOf(".");

        if (dotIndex === -1)
        {
            [[destination valueForKeyPath:keyPath] replaceObjectAtIndex:aRow withObject:newValue];
            continue;
        }

        var firstValue = [destination valueForKeyPath:keyPath.substring(0, dotIndex)],
            secondPart = keyPath.substring(dotIndex + 1);

        if (![firstValue isKindOfClass:[CPArray class]])
        {
            [[firstValue valueForKeyPath:secondPart] replaceObjectAtIndex:aRow withObject:newValue];
            continue;
        }

        var target = [firstValue objectAtIndex:aRow],
            oldValue = [target valueForKeyPath:secondPart];

        if (oldValue === newValue)
            continue;

        /* FSArrayController records the change for undo.  */
        if ([destination respondsToSelector:@selector(setValue:target:forKeyPath:oldValue:)])
            [destination setValue:newValue target:target forKeyPath:secondPart oldValue:oldValue];
        else
            [target setValue:newValue forKeyPath:secondPart];
    }
}

@end
