/* -*-objc-*-
   GSMarkupTagTableView.j - <tableView>

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * <scrollView>
 *   <tableView valueBinding="#CPOwner.controller" zebra="yes" autosaveName="..."
 *              doubleAction="open:" target="#CPOwner" delegate="#CPOwner"
 *              allowsMultipleSelection="no" allowsEmptySelection="yes"
 *              rowHeight="22" intercellSpacing="3 2" gridStyleMask="vertical|horizontal"
 *              gridColor="lightGray" selectionHighlightStyle="regular|sourceList|none"
 *              columnAutoresizingStyle="none|uniform|lastColumnOnly|firstColumnOnly|sequential|reverseSequential"
 *              headerHidden="no">
 *       <tableColumn identifier="name" title="Name"/>
 *   </tableView>
 * </scrollView>
 */

@import <AppKit/CPTableView.j>
@import "GSMarkupTagControl.j"
@import "GSMarkupTagTableColumn.j"
@import "GSMarkupTagFoundation.j"

@implementation FSTableView : CPTableView
{
    CPProgressIndicator _spinner;
    CPView              _currentFirstResponder;
}

- (void)_commitDataViewObjectValue:(id)aSender
{
    [self _commitDataViewObjectValue:aSender forColumn:self._editingColumn andRow:self._editingRow];
}

/* Spinner shown while the bound controller loads its content.  */
- (void)_startAnimation:(id)aSender
{
    if (_spinner)
        return;

    var frame = [[self superview] frame],
        spinner = [[CPProgressIndicator alloc] initWithFrame:CGRectMake(frame.size.width / 2 - 32, frame.size.height / 2, 64, 64)];

    [spinner setStyle:CPProgressIndicatorSpinningStyle];
    [spinner setIndeterminate:YES];
    [self addSubview:spinner];
    [spinner startAnimation:self];

    _spinner = spinner;
}

- (void)_stopAnimation:(id)aSender
{
    if (!_spinner)
        return;

    [_spinner stopAnimation:self];
    [_spinner removeFromSuperview];
    _spinner = nil;
}

/* Columns keep the widths from the markup.  */
- (void)sizeToFit
{
}

- (id)_contentController
{
    var binding = [CPBinder getBinding:@"content" forObject:self] || [CPBinder getBinding:@"value" forObject:[[self tableColumns] firstObject]];
    return binding ? [binding._info objectForKey:CPObservedObjectKey] : nil;
}

- (void)undo:(id)aSender
{
    var controller = [self _contentController];

    if ([controller respondsToSelector:@selector(undo)])
        [controller undo];
}

- (void)redo:(id)aSender
{
    var controller = [self _contentController];

    if ([controller respondsToSelector:@selector(redo)])
        [controller redo];
}

/*! Index of the column with the given identifier, or -1.  */
- (int)findColumnWithTitle:(CPString)anIdentifier
{
    var columns = [self tableColumns];

    for (var i = 0; i < columns.length; i++)
        if ([columns[i] identifier] === anIdentifier)
            return i;

    return -1;
}

/* Tab moves the editor to the next editable column of the selected row.  */
- (BOOL)performKeyEquivalent:(CPEvent)anEvent
{
    if ([anEvent keyCode] === CPTabKeyCode && _currentFirstResponder)
    {
        var column = [self columnForView:_currentFirstResponder] + 1,
            row = [self selectedRow],
            delegate = [self delegate];

        _currentFirstResponder = nil;

        if (column > 0 && column < [self numberOfColumns] && row >= 0)
        {
            var tableColumn = [[self tableColumns] objectAtIndex:column],
                allowed = [tableColumn isEditable];

            if (allowed && delegate && [delegate respondsToSelector:@selector(tableView:shouldEditTableColumn:row:)])
                allowed = [delegate tableView:self shouldEditTableColumn:tableColumn row:row];

            if (allowed)
                [self editColumn:column row:row withEvent:anEvent select:YES];
        }

        return YES;
    }

    return [super performKeyEquivalent:anEvent];
}

- (void)_init
{
    [super _init];

    var element = self._DOMElement;

    if (!element)
        return;

    element.addEventListener("keydown", function(anEvent)
    {
        if (anEvent.keyCode === 9)
        {
            var window = [self window];

            self._currentFirstResponder = [window firstResponder];
            [window makeFirstResponder:self];
        }
    }, NO);
}

@end


@implementation GSMarkupTagTableView : GSMarkupTagControl

+ (CPString)tagName
{
    return @"tableView";
}

+ (Class)platformObjectClass
{
    return [FSTableView class];
}

+ (CPArray)attributeSpecs
{
    var gridMasks = {
        "none": GSConstant("CPTableViewGridNone"),
        "vertical": GSConstant("CPTableViewSolidVerticalGridLineMask"),
        "horizontal": GSConstant("CPTableViewSolidHorizontalGridLineMask"),
        "dashedHorizontal": GSConstant("CPTableViewDashedHorizontalGridLineMask")
    };

    return [super attributeSpecs].concat([
        GSAttr(@"doubleAction",                         GSMarkupSelectorAttribute,  @selector(setDoubleAction:)),
        GSAttr(@"allowsColumnReordering",               GSMarkupBoolAttribute,      @selector(setAllowsColumnReordering:)),
        GSAttr(@"allowsColumnResizing",                 GSMarkupBoolAttribute,      @selector(setAllowsColumnResizing:)),
        GSAttr(@"allowsMultipleSelection",              GSMarkupBoolAttribute,      @selector(setAllowsMultipleSelection:)),
        GSAttr(@"allowsEmptySelection",                 GSMarkupBoolAttribute,      @selector(setAllowsEmptySelection:)),
        GSAttr(@"allowsColumnSelection",                GSMarkupBoolAttribute,      @selector(setAllowsColumnSelection:)),
        GSAttr(@"usesAlternatingRowBackgroundColors",   GSMarkupBoolAttribute,      @selector(setUsesAlternatingRowBackgroundColors:)),
        GSAttr(@"zebra",                                GSMarkupBoolAttribute,      @selector(setUsesAlternatingRowBackgroundColors:)),
        GSAttr(@"gridColor",                            GSMarkupColorAttribute,     @selector(setGridColor:)),
        GSAttr(@"gridStyleMask",                        GSMarkupMaskAttribute,      @selector(setGridStyleMask:), gridMasks),
        GSAttr(@"drawsGrid",                            GSMarkupBoolAttribute,      function(aTableView, aFlag)
        {
            GSPerformIfResponds(aTableView, @selector(setGridStyleMask:), aFlag ? (gridMasks.vertical | gridMasks.horizontal) : gridMasks.none);
        }),
        GSAttr(@"rowHeight",                            GSMarkupFloatAttribute,     @selector(setRowHeight:)),
        GSAttr(@"intercellSpacing",                     GSMarkupSizeAttribute,      @selector(setIntercellSpacing:)),
        GSAttr(@"selectionHighlightStyle",              GSMarkupEnumAttribute,      @selector(setSelectionHighlightStyle:), {
            "regular": GSConstant("CPTableViewSelectionHighlightStyleRegular"),
            "sourceList": GSConstant("CPTableViewSelectionHighlightStyleSourceList"),
            "none": GSConstant("CPTableViewSelectionHighlightStyleNone") }),
        GSAttr(@"hideSelection",                        GSMarkupBoolAttribute,      function(aTableView, aFlag)
        {
            if (aFlag)
                [aTableView setSelectionHighlightStyle:CPTableViewSelectionHighlightStyleNone];
        }),
        GSAttr(@"columnAutoresizingStyle",              GSMarkupEnumAttribute,      @selector(setColumnAutoresizingStyle:), {
            "none": GSConstant("CPTableViewNoColumnAutoresizing"),
            "uniform": GSConstant("CPTableViewUniformColumnAutoresizingStyle"),
            "sequential": GSConstant("CPTableViewSequentialColumnAutoresizingStyle"),
            "reverseSequential": GSConstant("CPTableViewReverseSequentialColumnAutoresizingStyle"),
            "lastColumnOnly": GSConstant("CPTableViewLastColumnOnlyAutoresizingStyle"),
            "firstColumnOnly": GSConstant("CPTableViewFirstColumnOnlyAutoresizingStyle") }),
        GSAttr(@"headerHidden",                         GSMarkupBoolAttribute,      function(aTableView, aFlag)
        {
            if (aFlag)
            {
                [aTableView setHeaderView:nil];
                [aTableView setCornerView:nil];
            }
        }),
        GSAttr(@"verticalMotionCanBeginDrag",           GSMarkupBoolAttribute,      @selector(setVerticalMotionCanBeginDrag:))
    ]);
}

- (id)initPlatformObject:(id)aPlatformObject
{
    aPlatformObject = [super initPlatformObject:aPlatformObject];

    var columns = [self tagContent];

    for (var i = 0; i < columns.length; i++)
        if ([columns[i] isKindOfClass:[GSMarkupTagTableColumn class]])
            [aPlatformObject addTableColumn:[columns[i] platformObject]];

    return aPlatformObject;
}

/* The generic view sizing causes layout problems for tables, so it is skipped.  */
- (id)postInitPlatformObject:(id)aPlatformObject
{
    var autosaveName = [_attributes objectForKey:@"autosaveName"];

    /* After all columns exist: reads the saved column order and widths.  */
    if (autosaveName)
    {
        [aPlatformObject setAutosaveName:autosaveName];
        [aPlatformObject setAutosaveTableColumns:YES];
    }

    return aPlatformObject;
}

@end
