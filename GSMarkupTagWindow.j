/* -*-objc-*-
   GSMarkupTagWindow.j - <window>, <panel>

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * <window title="Main" bridge="yes" center="yes" autosaveName="main"
 *         titled closable miniaturizable resizable borderless
 *         texturedBackground HUD modal utility fullSizeContentView
 *         x y width height contentWidth contentHeight
 *         minWidth minHeight maxWidth maxHeight
 *         visible="yes" keyWindow="no" mainWindow="no"
 *         backgroundColor hasShadow alphaValue movable
 *         movableByWindowBackground level="normal|floating"
 *         delegate="#CPOwner" initialFirstResponder="#field">
 *     <toolbar> ... </toolbar>      optional
 *     <vbox> ... </vbox>            the content view
 * </window>
 *
 * Windows are visible by default; with keyWindow="yes" they also become
 * key.  If "resizable" is not given, the window is resizable in the
 * directions in which its content expands.
 *
 * <panel floating="yes" becomesKeyOnlyIfNeeded="yes" worksWhenModal="yes">
 */

@import <AppKit/CPWindow.j>
@import <AppKit/CPPanel.j>
@import "GSMarkupTagObjectAdditions.j"
@import "GSMarkupTagView.j"

/*
 * Frame autosaving (missing in Cappuccino).  The frame is stored in the
 * user defaults under "CPWindow Frame <name>" whenever the window moves or
 * resizes.
 */
var GSWindowFrameKeyPrefix = @"CPWindow Frame ";

@implementation CPWindow (GSAutosaving)

- (void)setFrameAutosaveName:(CPString)aName
{
    var center = [CPNotificationCenter defaultCenter];

    [center removeObserver:self name:CPWindowDidMoveNotification object:self];
    [center removeObserver:self name:CPWindowDidResizeNotification object:self];

    self._gsFrameAutosaveName = aName;

    if (!aName)
        return;

    [center addObserver:self selector:@selector(_gsSaveFrame:) name:CPWindowDidMoveNotification object:self];
    [center addObserver:self selector:@selector(_gsSaveFrame:) name:CPWindowDidResizeNotification object:self];
}

- (CPString)frameAutosaveName
{
    return self._gsFrameAutosaveName;
}

- (void)_gsSaveFrame:(CPNotification)aNotification
{
    if (self._gsFrameAutosaveName && ![self isFullPlatformWindow])
        [[CPUserDefaults standardUserDefaults] setObject:CGStringFromRect([self frame]) forKey:GSWindowFrameKeyPrefix + self._gsFrameAutosaveName];
}

/*! Restores a saved frame; returns NO if there is none.  */
- (BOOL)setFrameUsingName:(CPString)aName
{
    if (!aName || [self isFullPlatformWindow])
        return NO;

    var saved = [[CPUserDefaults standardUserDefaults] objectForKey:GSWindowFrameKeyPrefix + aName];

    if (!saved)
        return NO;

    var frame = CGRectFromString(saved),
        minSize = [self minSize];

    frame.size.width = MAX(frame.size.width, minSize.width);
    frame.size.height = MAX(frame.size.height, minSize.height);

    [self setFrame:frame display:NO];

    return YES;
}

@end


@implementation GSMarkupTagWindow : GSMarkupTagObject

+ (CPString)tagName
{
    return @"window";
}

+ (Class)platformObjectClass
{
    return [CPWindow class];
}

+ (BOOL)useInstanceOfAttribute
{
    return YES;
}

+ (CPArray)localizableAttributes
{
    return [@"title"];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"backgroundColor",              GSMarkupColorAttribute, @selector(setBackgroundColor:)),
        GSAttr(@"hasShadow",                    GSMarkupBoolAttribute,  @selector(setHasShadow:)),
        GSAttr(@"alphaValue",                   GSMarkupFloatAttribute, @selector(setAlphaValue:)),
        GSAttr(@"movable",                      GSMarkupBoolAttribute,  @selector(setMovable:)),
        GSAttr(@"movableByWindowBackground",    GSMarkupBoolAttribute,  @selector(setMovableByWindowBackground:)),
        GSAttr(@"acceptsMouseMovedEvents",      GSMarkupBoolAttribute,  @selector(setAcceptsMouseMovedEvents:)),
        GSAttr(@"showsResizeIndicator",         GSMarkupBoolAttribute,  @selector(setShowsResizeIndicator:)),
        GSAttr(@"releasedWhenClosed",           GSMarkupBoolAttribute,  @selector(setReleasedWhenClosed:)),
        GSAttr(@"level",                        GSMarkupEnumAttribute,  @selector(setLevel:), {
            "normal": GSConstant("CPNormalWindowLevel"), "floating": GSConstant("CPFloatingWindowLevel"),
            "modalPanel": GSConstant("CPModalPanelWindowLevel"), "popUpMenu": GSConstant("CPPopUpMenuWindowLevel"),
            "status": GSConstant("CPStatusWindowLevel") })
    ]);
}

- (int)_styleMask
{
    var style = CPTitledWindowMask | CPClosableWindowMask | CPMiniaturizableWindowMask | CPResizableWindowMask,
        flags = [
            ["titled",              CPTitledWindowMask,                             YES],
            ["closable",            CPClosableWindowMask,                           YES],
            ["miniaturizable",      CPMiniaturizableWindowMask,                     YES],
            ["HUD",                 GSConstant("CPHUDBackgroundWindowMask"),        NO],
            ["bridge",              GSConstant("CPBorderlessBridgeWindowMask"),     NO],
            ["modal",               GSConstant("CPDocModalWindowMask"),             NO],
            ["texturedBackground",  GSConstant("CPTexturedBackgroundWindowMask"),   NO],
            ["utility",             GSConstant("CPUtilityWindowMask"),              NO],
            ["fullSizeContentView", GSConstant("CPFullSizeContentViewWindowMask"),  NO]
        ];

    for (var i = 0; i < flags.length; i++)
    {
        var flag = [self boolValueForAttribute:flags[i][0]],
            mask = flags[i][1];

        if (mask === undefined)
            continue;

        if (flag === 1)
            style |= mask;
        else if (flag === 0)
            style &= ~mask;
    }

    if ([self boolValueForAttribute:@"borderless"] === 1)
        style = CPBorderlessWindowMask | (style & (GSConstant("CPBorderlessBridgeWindowMask") || 0));

    return style;
}

- (CGSize)_floatSizeForWidthKey:(CPString)aWidthKey heightKey:(CPString)aHeightKey base:(CGSize)aBase
{
    var size = CGSizeMakeCopy(aBase),
        width = parseFloat([_attributes objectForKey:aWidthKey]),
        height = parseFloat([_attributes objectForKey:aHeightKey]);

    if (width > 0)
        size.width = width;

    if (height > 0)
        size.height = height;

    return size;
}

- (id)initPlatformObject:(id)aPlatformObject
{
    var style = [self _styleMask],
        contentRect = CGRectMake(200, 324, 162, 100),
        content = [self tagContent],
        toolbarTag = nil,
        contentTag = nil,
        forbidHorizontalResize = NO,
        forbidVerticalResize = NO;

    /* The first non-toolbar child is the content view.  */
    for (var i = 0; i < content.length; i++)
    {
        if ([content[i] respondsToSelector:@selector(isToolbarTag)])
            toolbarTag = toolbarTag || content[i];
        else
            contentTag = contentTag || content[i];
    }

    var contentView = contentTag ? [contentTag platformObject] : nil;

    if (![contentView isKindOfClass:[CPView class]])
        contentView = nil;

    if (contentView)
        contentRect.size = CGSizeMakeCopy([contentView frameSize]);

    /* Resizability: explicit, or derived from the content's expansion.  */
    var resizable = [self boolValueForAttribute:@"resizable"];

    if (resizable === 0)
        style &= ~CPResizableWindowMask;
    else if (resizable === 1)
        style |= CPResizableWindowMask;
    else if (contentView)
    {
        var hAlignment = [contentTag respondsToSelector:@selector(gsAutoLayoutHAlignment)] ? [contentTag gsAutoLayoutHAlignment] : GSAutoLayoutAlignmentUnset,
            vAlignment = [contentTag respondsToSelector:@selector(gsAutoLayoutVAlignment)] ? [contentTag gsAutoLayoutVAlignment] : GSAutoLayoutAlignmentUnset;

        if (hAlignment === GSAutoLayoutAlignmentUnset)
            hAlignment = [contentView autolayoutDefaultHorizontalAlignment];

        if (vAlignment === GSAutoLayoutAlignmentUnset)
            vAlignment = [contentView autolayoutDefaultVerticalAlignment];

        var hExpands = hAlignment === GSAutoLayoutExpand,
            vExpands = vAlignment === GSAutoLayoutExpand;

        if (!hExpands && !vExpands)
            style &= ~CPResizableWindowMask;
        else
        {
            forbidHorizontalResize = !hExpands;
            forbidVerticalResize = !vExpands;
        }
    }

    aPlatformObject = [aPlatformObject initWithContentRect:contentRect styleMask:style];

    if (toolbarTag)
        [aPlatformObject setToolbar:[toolbarTag platformObject]];

    if (contentView)
    {
        /* The content view always fills the window; put it in a box to
         * control its alignment.  */
        [contentView setAutoresizingMask:CPViewWidthSizable | CPViewHeightSizable];
        [aPlatformObject setContentView:contentView];
    }

    /* contentWidth / contentHeight  */
    var contentSize = [[aPlatformObject contentView] frameSize],
        newContentSize = [self _floatSizeForWidthKey:@"contentWidth" heightKey:@"contentHeight" base:contentSize];

    if (!CGSizeEqualToSize(contentSize, newContentSize))
        [aPlatformObject setFrameSize:[aPlatformObject frameRectForContentRect:CGRectMake(0, 0, newContentSize.width, newContentSize.height)].size];

    /* x, y, width, height  */
    var frame = [aPlatformObject frame],
        x = parseFloat([_attributes objectForKey:@"x"]),
        y = parseFloat([_attributes objectForKey:@"y"]),
        newSize = [self _floatSizeForWidthKey:@"width" heightKey:@"height" base:frame.size];

    if (!isNaN(x) || !isNaN(y) || !CGSizeEqualToSize(newSize, frame.size))
    {
        if (!isNaN(x))
            frame.origin.x = x;

        if (!isNaN(y))
            frame.origin.y = y;

        frame.size = newSize;
        [aPlatformObject setFrame:frame display:NO];
    }

    /* Minimum size: from the content, unless overridden.  */
    var minimumContentSize = contentView ? [contentView minimumSizeForContent] : nil;

    if (!minimumContentSize)
        minimumContentSize = CGSizeMake(100, 100);

    var minSize = [CPWindow frameRectForContentRect:CGRectMake(0, 0, minimumContentSize.width, minimumContentSize.height)
                                          styleMask:[aPlatformObject styleMask]].size;

    [aPlatformObject setMinSize:[self _floatSizeForWidthKey:@"minWidth" heightKey:@"minHeight" base:minSize]];

    /* Maximum size.  */
    var maxSize = CGSizeMakeCopy([aPlatformObject maxSize]);

    if (forbidHorizontalResize)
        maxSize.width = [aPlatformObject frame].size.width;

    if (forbidVerticalResize)
        maxSize.height = [aPlatformObject frame].size.height;

    maxSize = [self _floatSizeForWidthKey:@"maxWidth" heightKey:@"maxHeight" base:maxSize];

    if (!CGSizeEqualToSize(maxSize, [aPlatformObject maxSize]))
        [aPlatformObject setMaxSize:maxSize];

    var title = [self localizedStringValueForAttribute:@"title"];

    if (title !== nil)
        [aPlatformObject setTitle:title];

    if ([self boolValueForAttribute:@"center"] === 1)
        [aPlatformObject center];

    /* Last: the user's saved frame overrides everything.  */
    var autosaveName = [_attributes objectForKey:@"autosaveName"];

    if (autosaveName)
    {
        [aPlatformObject setFrameUsingName:autosaveName];
        [aPlatformObject setFrameAutosaveName:autosaveName];
    }

    return aPlatformObject;
}

- (id)postInitPlatformObject:(id)aWindow
{
    var visible = [self boolValueForAttribute:@"visible"],
        keyWindow = [self boolValueForAttribute:@"keyWindow"];

    /* Visible by default, key only if asked (making windows key by
     * default caused binding problems).  */
    if (visible !== 0 && keyWindow === 1)
        [aWindow makeKeyAndOrderFront:nil];
    else if (visible !== 0)
        [aWindow orderFront:nil];
    else if (keyWindow === 1)
        [aWindow makeKeyWindow];

    if ([self boolValueForAttribute:@"mainWindow"] === 1)
        [aWindow makeMainWindow];

    return aWindow;
}

@end


@implementation GSMarkupTagPanel : GSMarkupTagWindow

+ (CPString)tagName
{
    return @"panel";
}

+ (Class)platformObjectClass
{
    return [CPPanel class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"floating",                 GSMarkupBoolAttribute, @selector(setFloatingPanel:)),
        GSAttr(@"becomesKeyOnlyIfNeeded",   GSMarkupBoolAttribute, @selector(setBecomesKeyOnlyIfNeeded:)),
        GSAttr(@"worksWhenModal",           GSMarkupBoolAttribute, @selector(setWorksWhenModal:))
    ]);
}

@end
