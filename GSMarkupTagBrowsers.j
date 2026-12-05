/* -*-objc-*-
   GSMarkupTagBrowsers.j - <outlineView>, <browser>

   Author: Daniel Boehringer

   This library is free software; you can redistribute it and/or
   modify it under the terms of the GNU Library General Public
   License as published by the Free Software Foundation; either
   version 2 of the License, or (at your option) any later version.
*/

@import "GSMarkupTagTableView.j"

/*
 * <scrollView>
 *   <outlineView valueBinding="tree" outlineTableColumn="name"
 *                indentationPerLevel="16" indentationMarkerFollowsDataView="yes">
 *     <tableColumn identifier="name" title="Name"/>
 *   </outlineView>
 * </scrollView>
 *
 * valueBinding names a <treeController>; its arrangedObjects and
 * selectionIndexPaths are bound, and every column to
 * arrangedObjects.<identifier>.  Alternatively use dataSource="#..." and
 * delegate="#...".  All <tableView> attributes are supported.
 */
@implementation GSMarkupTagOutlineView : GSMarkupTagTableView

+ (CPString)tagName
{
    return @"outlineView";
}

+ (Class)platformObjectClass
{
    return [CPOutlineView class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"indentationPerLevel",              GSMarkupFloatAttribute, @selector(setIndentationPerLevel:)),
        GSAttr(@"indentationMarkerFollowsDataView", GSMarkupBoolAttribute,  @selector(setIndentationMarkerFollowsDataView:))
    ]);
}

- (id)initPlatformObject:(id)anOutlineView
{
    /* FSTableColumn reads rows by index, which does not work with tree
     * controllers: use plain columns.  */
    var columnTags = [self tagContent];

    for (var i = 0; i < columnTags.length; i++)
        columnTags[i]._gsUsesPlainColumn = YES;

    anOutlineView = [super initPlatformObject:anOutlineView];

    var identifier = [_attributes objectForKey:@"outlineTableColumn"],
        columns = [anOutlineView tableColumns],
        outlineColumn = nil;

    for (var i = 0; i < columns.length && !outlineColumn; i++)
        if (!identifier || [columns[i] identifier] === identifier)
            outlineColumn = columns[i];

    if (outlineColumn)
        [anOutlineView setOutlineTableColumn:outlineColumn];

    return anOutlineView;
}

@end


/*
 * <browser delegate="#CPOwner" allowsMultipleSelection="no"
 *          allowsEmptySelection="yes" rowHeight="22" minColumnWidth="120"
 *          imageWidth="16" autohidesScroller="yes" action="browse:" target="#CPOwner"/>
 *
 * The delegate provides the content (rootItemForBrowser:,
 * browser:numberOfChildrenOfItem:, browser:child:ofItem:, ...).
 */
@implementation GSMarkupTagBrowser : GSMarkupTagControl

+ (CPString)tagName
{
    return @"browser";
}

+ (Class)platformObjectClass
{
    return [CPBrowser class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"allowsMultipleSelection",  GSMarkupBoolAttribute,  @selector(setAllowsMultipleSelection:)),
        GSAttr(@"allowsEmptySelection",     GSMarkupBoolAttribute,  @selector(setAllowsEmptySelection:)),
        GSAttr(@"rowHeight",                GSMarkupFloatAttribute, @selector(setRowHeight:)),
        GSAttr(@"minColumnWidth",           GSMarkupFloatAttribute, @selector(setMinColumnWidth:)),
        GSAttr(@"imageWidth",               GSMarkupFloatAttribute, @selector(setImageWidth:)),
        GSAttr(@"autohidesScroller",        GSMarkupBoolAttribute,  @selector(setAutohidesScroller:))
    ]);
}

- (id)initPlatformObject:(id)aBrowser
{
    [self setDefaultValue:@"400" forAttribute:@"width"];
    [self setDefaultValue:@"200" forAttribute:@"height"];

    return [super initPlatformObject:aBrowser];
}

@end
