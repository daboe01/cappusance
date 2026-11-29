/* -*-objc-*-
   GSMarkupTagSplitView.j - <splitView>

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * <splitView vertical="yes" autosaveName="mainSplit"
 *            dividerStyle="thin|thick|paneSplitter" delegate="#CPOwner">
 *     <view .../> <view .../>
 * </splitView>
 */

@import "GSMarkupTagView.j"
@import "CPSplitView+GSAutosaveFix.j"

@implementation GSMarkupTagSplitView : GSMarkupTagView

+ (CPString)tagName
{
    return @"splitView";
}

+ (Class)platformObjectClass
{
    return [CPSplitView class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"dividerStyle", GSMarkupEnumAttribute, @selector(setDividerStyle:), {
            "thick": GSConstant("CPSplitViewDividerStyleThick"),
            "thin": GSConstant("CPSplitViewDividerStyleThin"),
            "paneSplitter": GSConstant("CPSplitViewDividerStylePaneSplitter") }),
        GSAttr(@"isPaneSplitter", GSMarkupBoolAttribute, @selector(setIsPaneSplitter:)),
        GSAttr(@"arrangesAllSubviews", GSMarkupBoolAttribute, @selector(setArrangesAllSubviews:))
    ]);
}

- (id)initPlatformObject:(id)aPlatformObject
{
    aPlatformObject = [aPlatformObject initWithFrame:[self _initialFrame]];

    [aPlatformObject setVertical:[self boolValueForAttribute:@"vertical"] !== 0];

    /* autosaveName is set later (see postInit), otherwise the initial
     * layout passes would overwrite the saved positions.  */
    var content = [self tagContent];

    for (var i = 0; i < content.length; i++)
    {
        var view = [content[i] platformObject];

        if ([view isKindOfClass:[CPView class]])
            [aPlatformObject addSubview:view];
    }

    return aPlatformObject;
}

- (void)_delayedRestoreFromAutosave:(CPSplitView)aSplitView
{
    [aSplitView setAutosaveName:[_attributes objectForKey:@"autosaveName"]];
    [aSplitView _restoreFromAutosave];

    if ([aSplitView respondsToSelector:@selector(_updateRatios)])
        [aSplitView _updateRatios];

    [aSplitView adjustSubviews];

    aSplitView._shouldRestoreFromAutosaveUnlessFrameSize = CGSizeMakeCopy([aSplitView frameSize]);

    /* Re-enable autosaving once the user drags a divider.  */
    [[CPNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(_splitViewDidResizeSubviews:)
                                                 name:CPSplitViewDidResizeSubviewsNotification
                                               object:aSplitView];
}

- (void)_splitViewDidResizeSubviews:(CPNotification)aNotification
{
    var splitView = [aNotification object];

    /* Only divider drags happen while the mouse is down.  */
    var event = [CPApp currentEvent];

    if (event && ([event type] === CPLeftMouseDragged || [event type] === CPLeftMouseUp))
    {
        splitView._shouldRestoreFromAutosaveUnlessFrameSize = nil;
        [splitView _autosave];
    }
}

- (id)postInitPlatformObject:(id)aPlatformObject
{
    aPlatformObject = [super postInitPlatformObject:aPlatformObject];

    if ([_attributes objectForKey:@"autosaveName"])
    {
        [[CPRunLoop currentRunLoop] performSelector:@selector(_delayedRestoreFromAutosave:)
                                             target:self
                                           argument:aPlatformObject
                                              order:0
                                              modes:[CPDefaultRunLoopMode]];
    }
    else
        [aPlatformObject adjustSubviews];

    return aPlatformObject;
}

@end
