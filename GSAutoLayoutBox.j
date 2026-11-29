/* -*-objc-*-
   GSAutoLayoutBox.j - common implementation of GSAutoLayoutHBox and
   GSAutoLayoutVBox

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Date: January 2003
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance

   This library is free software; you can redistribute it and/or
   modify it under the terms of the GNU Library General Public
   License as published by the Free Software Foundation; either
   version 2 of the License, or (at your option) any later version.
*/

/*
 * A box lays out its views along a *main* axis (horizontal for an hbox,
 * vertical for a vbox) using one line of a main layout manager (standard or
 * proportional).  Each view also gets its own line in a *cross* layout
 * manager (always standard) so that all views share the same cross length
 * while being aligned individually inside it.
 */

@import <AppKit/AppKit.j>
@import "GSAutoLayoutDefaults.j"
@import "GSAutoLayoutManager.j"
@import "GSAutoLayoutStandardManager.j"
@import "GSAutoLayoutProportionalManager.j"


@implementation GSAutoLayoutBoxViewInfo : CPObject
{
    CPView                  _view;

    /* The minimum size.  Initially the frame size of the view when added;
     * can be changed with -setMinimumSize:forView:.  */
    CGSize                  _minimumSize;

    GSAutoLayoutAlignment   _hAlignment;
    GSAutoLayoutAlignment   _vAlignment;
    float                   _hBorder;
    float                   _vBorder;

    /* Relative size in proportional boxes.  */
    float                   _proportion;

    /* Line identifier of this view in the cross layout manager.  */
    id                      _column;
}

- (id)initWithView:(CPView)aView column:(id)aColumn
{
    self = [super init];

    if (self)
    {
        _view = aView;
        _column = aColumn;
        _minimumSize = CGSizeMakeCopy([aView frameSize]);
        _hAlignment = [aView autolayoutDefaultHorizontalAlignment];
        _vAlignment = [aView autolayoutDefaultVerticalAlignment];
        _hBorder = [aView autolayoutDefaultHorizontalBorder];
        _vBorder = [aView autolayoutDefaultVerticalBorder];
        _proportion = 1;
    }

    return self;
}

- (CPView)view
{
    return _view;
}

@end


@implementation GSAutoLayoutBox : CPView
{
    CPMutableArray          _viewInfo;
    BOOL                    _isVertical;

    GSAutoLayoutManager     _mainManager;
    GSAutoLayoutManager     _crossManager;
    id                      _line;

    float                   _forcedCrossLength;
    BOOL                    _displayAutoLayoutContainers;
}

/*! Subclasses return YES to lay out views top to bottom.  */
+ (BOOL)isVertical
{
    return NO;
}

- (id)init
{
    return [self initWithFrame:CGRectMakeZero()];
}

- (id)initWithFrame:(CGRect)aFrame
{
    self = [super initWithFrame:aFrame];

    if (self)
    {
        _isVertical = [[self class] isVertical];
        _viewInfo = [];
        _forcedCrossLength = -1;

        /* We do the layout; the OpenStep autoresizing must stay out of it.
         * We ourselves resize with our superview in case we are the top
         * level view of a window.  */
        [self setAutoresizesSubviews:NO];
        [self setAutoresizingMask:CPViewWidthSizable | CPViewHeightSizable];

        _crossManager = [[GSAutoLayoutStandardManager alloc] init];

        [[CPNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(_crossManagerChangedLayout:)
                                                     name:GSAutoLayoutManagerChangedLayoutNotification
                                                   object:_crossManager];

        [self setAutoLayoutManager:[[GSAutoLayoutStandardManager alloc] init]];
    }

    return self;
}

#pragma mark - Axis helpers

- (float)_mainLengthOfSize:(CGSize)aSize
{
    return _isVertical ? aSize.height : aSize.width;
}

- (float)_crossLengthOfSize:(CGSize)aSize
{
    return _isVertical ? aSize.width : aSize.height;
}

- (CGSize)_sizeWithMainLength:(float)aMain crossLength:(float)aCross
{
    return _isVertical ? CGSizeMake(aCross, aMain) : CGSizeMake(aMain, aCross);
}

- (GSAutoLayoutAlignment)_mainAlignmentOfInfo:(GSAutoLayoutBoxViewInfo)anInfo
{
    return _isVertical ? anInfo._vAlignment : anInfo._hAlignment;
}

- (GSAutoLayoutAlignment)_crossAlignmentOfInfo:(GSAutoLayoutBoxViewInfo)anInfo
{
    return _isVertical ? anInfo._hAlignment : anInfo._vAlignment;
}

- (float)_mainBorderOfInfo:(GSAutoLayoutBoxViewInfo)anInfo
{
    return _isVertical ? anInfo._vBorder : anInfo._hBorder;
}

- (float)_crossBorderOfInfo:(GSAutoLayoutBoxViewInfo)anInfo
{
    return _isVertical ? anInfo._hBorder : anInfo._vBorder;
}

#pragma mark - Layout managers

- (void)setBoxType:(GSAutoLayoutBoxType)aType
{
    if (aType == [self boxType])
        return;

    var managerClass = (aType == GSAutoLayoutProportionalBox) ? GSAutoLayoutProportionalManager : GSAutoLayoutStandardManager;

    [self setAutoLayoutManager:[[managerClass alloc] init]];
}

- (GSAutoLayoutBoxType)boxType
{
    return [_mainManager isKindOfClass:[GSAutoLayoutProportionalManager class]] ? GSAutoLayoutProportionalBox : GSAutoLayoutStandardBox;
}

/*!
    Sets the layout manager of the main axis.  Can be called at any time;
    existing views are transferred to the new manager.
*/
- (void)setAutoLayoutManager:(GSAutoLayoutManager)aManager
{
    if (aManager === _mainManager)
        return;

    var center = [CPNotificationCenter defaultCenter],
        forcedLength = -1;

    if (_mainManager)
    {
        forcedLength = _line._forcedLength;
        [center removeObserver:self name:GSAutoLayoutManagerChangedLayoutNotification object:_mainManager];
        [_mainManager removeLine:_line];
    }

    _mainManager = aManager;
    _line = [_mainManager addLine];

    if (forcedLength >= 0)
        [_mainManager forceLength:forcedLength ofLine:_line];

    [center addObserver:self
               selector:@selector(_mainManagerChangedLayout:)
                   name:GSAutoLayoutManagerChangedLayoutNotification
                 object:_mainManager];

    for (var i = 0; i < _viewInfo.length; i++)
        [_mainManager insertNewSegmentAtIndex:i inLine:_line];

    [self _pushAllInfoToMainManager];
}

- (GSAutoLayoutManager)autoLayoutManager
{
    return _mainManager;
}

- (void)_pushInfoToMainManagerAtIndex:(int)anIndex
{
    var info = _viewInfo[anIndex],
        border = [self _mainBorderOfInfo:info];

    [_mainManager setMinimumLength:[self _mainLengthOfSize:info._minimumSize]
                         alignment:[self _mainAlignmentOfInfo:info]
                         minBorder:border
                         maxBorder:border
                              span:1
                  ofSegmentAtIndex:anIndex
                            inLine:_line];

    if (info._proportion != 1)
        [_mainManager setMinimumLength:0 alwaysExpands:NO neverExpands:NO proportion:info._proportion ofLinePartAtIndex:anIndex];
    else
        [_mainManager removeInformationOnLinePartAtIndex:anIndex];
}

/* Re-pushes everything; needed whenever indices shift.  */
- (void)_pushAllInfoToMainManager
{
    [_mainManager removeInformationOnAllLineParts];

    for (var i = 0; i < _viewInfo.length; i++)
        [self _pushInfoToMainManagerAtIndex:i];

    [_mainManager updateLayout];
}

- (void)_pushInfoToCrossManager:(GSAutoLayoutBoxViewInfo)anInfo
{
    var border = [self _crossBorderOfInfo:anInfo];

    [_crossManager setMinimumLength:[self _crossLengthOfSize:anInfo._minimumSize]
                          alignment:[self _crossAlignmentOfInfo:anInfo]
                          minBorder:border
                          maxBorder:border
                               span:1
                   ofSegmentAtIndex:0
                             inLine:anInfo._column];
}

- (void)_updateInfoAtIndex:(int)anIndex
{
    if (anIndex < 0 || anIndex >= _viewInfo.length)
        return;

    [self _pushInfoToCrossManager:_viewInfo[anIndex]];
    [_crossManager updateLayout];

    [self _pushInfoToMainManagerAtIndex:anIndex];
    [_mainManager updateLayout];
}

#pragma mark - Views

- (int)_indexOfView:(CPView)aView
{
    for (var i = 0; i < _viewInfo.length; i++)
        if (_viewInfo[i]._view === aView)
            return i;

    return CPNotFound;
}

/*! Kept for compatibility with code calling the old private method.  */
- (GSAutoLayoutBoxViewInfo)infoForView:(CPView)aView
{
    var index = [self _indexOfView:aView];
    return index === CPNotFound ? nil : _viewInfo[index];
}

- (void)addView:(CPView)aView
{
    if (!aView || [self _indexOfView:aView] !== CPNotFound)
        return;

    var index = _viewInfo.length,
        info = [[GSAutoLayoutBoxViewInfo alloc] initWithView:aView column:[_crossManager addLine]];

    _viewInfo.push(info);
    [self addSubview:aView];

    [_crossManager insertNewSegmentAtIndex:0 inLine:info._column];

    if (_forcedCrossLength >= 0)
        [_crossManager forceLength:_forcedCrossLength ofLine:info._column];

    [_mainManager insertNewSegmentAtIndex:index inLine:_line];

    [self _updateInfoAtIndex:index];
}

- (void)removeView:(CPView)aView
{
    var index = [self _indexOfView:aView];

    if (index === CPNotFound)
        return;

    var info = _viewInfo[index];

    [_crossManager removeSegmentAtIndex:0 inLine:info._column];
    [_crossManager removeLine:info._column];
    [_mainManager removeSegmentAtIndex:index inLine:_line];

    _viewInfo.splice(index, 1);
    [aView removeFromSuperview];

    [_crossManager updateLayout];
    [self _pushAllInfoToMainManager];
}

- (int)numberOfViews
{
    return _viewInfo.length;
}

- (CPArray)views
{
    return _viewInfo.map(function(anInfo) { return anInfo._view; });
}

#pragma mark - Layout notifications

- (void)_mainManagerChangedLayout:(CPNotification)aNotification
{
    var size = [self frameSize],
        newSize = [self _sizeWithMainLength:[_mainManager lineLength] crossLength:[self _crossLengthOfSize:size]];

    [super setFrameSize:newSize];

    for (var i = 0; i < _viewInfo.length; i++)
    {
        var info = _viewInfo[i],
            s = [_mainManager layoutOfSegmentAtIndex:i inLine:_line],
            frame = [info._view frame];

        if (_isVertical)
        {
            frame.origin.y = s.position;
            frame.size.height = s.length;
        }
        else
        {
            frame.origin.x = s.position;
            frame.size.width = s.length;
        }

        [info._view setFrame:frame];
    }

    [self setNeedsDisplay:_displayAutoLayoutContainers];
}

- (void)_crossManagerChangedLayout:(CPNotification)aNotification
{
    var size = [self frameSize],
        newSize = [self _sizeWithMainLength:[self _mainLengthOfSize:size] crossLength:[_crossManager lineLength]];

    [super setFrameSize:newSize];

    for (var i = 0; i < _viewInfo.length; i++)
    {
        var info = _viewInfo[i],
            s = [_crossManager layoutOfSegmentAtIndex:0 inLine:info._column],
            frame = [info._view frame];

        if (_isVertical)
        {
            frame.origin.x = s.position;
            frame.size.width = s.length;
        }
        else
        {
            frame.origin.y = s.position;
            frame.size.height = s.length;
        }

        [info._view setFrame:frame];
    }
}

/* Legacy notification selector names (subclasses may have overridden them).  */
- (void)autoLayoutManagerChangedHLayout:(CPNotification)aNotification
{
    _isVertical ? [self _crossManagerChangedLayout:aNotification] : [self _mainManagerChangedLayout:aNotification];
}

- (void)autoLayoutManagerChangedVLayout:(CPNotification)aNotification
{
    _isVertical ? [self _mainManagerChangedLayout:aNotification] : [self _crossManagerChangedLayout:aNotification];
}

#pragma mark - Frame

- (void)_forceLayoutToSize:(CGSize)aSize
{
    if (!_viewInfo)
        return;

    _forcedCrossLength = [self _crossLengthOfSize:aSize];

    for (var i = 0; i < _viewInfo.length; i++)
        [_crossManager forceLength:_forcedCrossLength ofLine:_viewInfo[i]._column];

    [_crossManager updateLayout];

    [_mainManager forceLength:[self _mainLengthOfSize:aSize] ofLine:_line];
    [_mainManager updateLayout];
}

- (void)setFrame:(CGRect)aFrame
{
    [super setFrame:aFrame];
    [self _forceLayoutToSize:aFrame.size];
}

- (void)setFrameSize:(CGSize)aSize
{
    [super setFrameSize:aSize];
    [self _forceLayoutToSize:aSize];
}

#pragma mark - Per-view settings

- (void)setMinimumSize:(CGSize)aSize forView:(CPView)aView
{
    var index = [self _indexOfView:aView];

    if (index === CPNotFound)
        return;

    _viewInfo[index]._minimumSize = CGSizeMakeCopy(aSize);
    [self _updateInfoAtIndex:index];
}

- (CGSize)minimumSizeForView:(CPView)aView
{
    var info = [self infoForView:aView];
    return info ? CGSizeMakeCopy(info._minimumSize) : CGSizeMakeZero();
}

- (void)setHorizontalAlignment:(GSAutoLayoutAlignment)aFlag forView:(CPView)aView
{
    var index = [self _indexOfView:aView];

    if (index === CPNotFound)
        return;

    _viewInfo[index]._hAlignment = aFlag;
    [self _updateInfoAtIndex:index];
}

- (GSAutoLayoutAlignment)horizontalAlignmentForView:(CPView)aView
{
    var info = [self infoForView:aView];
    return info ? info._hAlignment : GSAutoLayoutAlignCenter;
}

- (void)setVerticalAlignment:(GSAutoLayoutAlignment)aFlag forView:(CPView)aView
{
    var index = [self _indexOfView:aView];

    if (index === CPNotFound)
        return;

    _viewInfo[index]._vAlignment = aFlag;
    [self _updateInfoAtIndex:index];
}

- (GSAutoLayoutAlignment)verticalAlignmentForView:(CPView)aView
{
    var info = [self infoForView:aView];
    return info ? info._vAlignment : GSAutoLayoutAlignCenter;
}

- (void)setHorizontalBorder:(float)aBorder forView:(CPView)aView
{
    var index = [self _indexOfView:aView];

    if (index === CPNotFound)
        return;

    _viewInfo[index]._hBorder = aBorder;
    [self _updateInfoAtIndex:index];
}

- (float)horizontalBorderForView:(CPView)aView
{
    var info = [self infoForView:aView];
    return info ? info._hBorder : 0;
}

- (void)setVerticalBorder:(float)aBorder forView:(CPView)aView
{
    var index = [self _indexOfView:aView];

    if (index === CPNotFound)
        return;

    _viewInfo[index]._vBorder = aBorder;
    [self _updateInfoAtIndex:index];
}

- (float)verticalBorderForView:(CPView)aView
{
    var info = [self infoForView:aView];
    return info ? info._vBorder : 0;
}

- (void)setProportion:(float)aProportion forView:(CPView)aView
{
    var index = [self _indexOfView:aView];

    if (index === CPNotFound)
        return;

    _viewInfo[index]._proportion = aProportion;
    [self _pushInfoToMainManagerAtIndex:index];
    [_mainManager updateLayout];
}

- (float)proportionForView:(CPView)aView
{
    var info = [self infoForView:aView];
    return info ? info._proportion : 1;
}

#pragma mark - Our own autolayout defaults

- (GSAutoLayoutAlignment)_combinedAlignmentUsingKey:(CPString)aKey
{
    var weak = NO;

    for (var i = 0; i < _viewInfo.length; i++)
    {
        var flag = _viewInfo[i][aKey];

        if (flag === GSAutoLayoutExpand)
            return GSAutoLayoutExpand;

        if (flag === GSAutoLayoutWeakExpand)
            weak = YES;
    }

    return weak ? GSAutoLayoutWeakExpand : GSAutoLayoutAlignCenter;
}

- (GSAutoLayoutAlignment)autolayoutDefaultHorizontalAlignment
{
    return [self _combinedAlignmentUsingKey:@"_hAlignment"];
}

- (GSAutoLayoutAlignment)autolayoutDefaultVerticalAlignment
{
    return [self _combinedAlignmentUsingKey:@"_vAlignment"];
}

- (float)autolayoutDefaultHorizontalBorder
{
    return 0;
}

- (float)autolayoutDefaultVerticalBorder
{
    return 0;
}

- (void)sizeToFitContent
{
    [self setFrameSize:[self minimumSizeForContent]];
}

- (CGSize)minimumSizeForContent
{
    return [self _sizeWithMainLength:[_mainManager minimumLineLength] crossLength:[_crossManager minimumLineLength]];
}

#pragma mark - Debug drawing

- (void)setDisplayAutoLayoutContainers:(BOOL)flag
{
    [super setDisplayAutoLayoutContainers:flag];
    _displayAutoLayoutContainers = flag;
    [self setNeedsDisplay:YES];
}

- (void)drawRect:(CGRect)aRect
{
    if (!_displayAutoLayoutContainers)
        return;

    var context = [[CPGraphicsContext currentContext] graphicsPort],
        bounds = [self bounds];

    CGContextSetStrokeColor(context, [CPColor redColor]);
    CGContextSetLineWidth(context, 1.0);
    CGContextStrokeRect(context, CGRectInset(bounds, 0.5, 0.5));

    /* A thinner line at each line part boundary.  */
    CGContextSetStrokeColor(context, [CPColor colorWithRed:1.0 green:0.0 blue:0.0 alpha:0.4]);

    for (var i = 1, count = [_mainManager linePartCount]; i < count; i++)
    {
        var position = [_mainManager layoutOfLinePartAtIndex:i].position;

        CGContextBeginPath(context);

        if (_isVertical)
        {
            CGContextMoveToPoint(context, CGRectGetMinX(bounds), position);
            CGContextAddLineToPoint(context, CGRectGetMaxX(bounds), position);
        }
        else
        {
            CGContextMoveToPoint(context, position, CGRectGetMinY(bounds));
            CGContextAddLineToPoint(context, position, CGRectGetMaxY(bounds));
        }

        CGContextStrokePath(context);
    }
}

@end
