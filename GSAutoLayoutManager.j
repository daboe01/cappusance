/* -*-objc-*-
   GSAutoLayoutManager.j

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
 * A GSAutoLayoutManager lays out one or more *lines*.  Each line is made of
 * *segments* (normally one segment per view).  All lines managed by the same
 * manager have the same total length and are divided into the same *line
 * parts* (think: table columns); a segment occupies `span` consecutive line
 * parts.
 *
 * For each segment the client sets: the minimum length of its contents, the
 * min/max border around them, the alignment (expand, weak expand, min,
 * center, max) and the span.  For each line part a client may set a minimum
 * length, always/never-expand flags and a proportion.
 *
 * Clients register a line with -addLine (and get back an opaque identifier),
 * set segment information, optionally force the line length, and call
 * -updateLayout.  When the layout changes the manager posts
 * GSAutoLayoutManagerChangedLayoutNotification, after which clients read the
 * result with -layoutOfSegmentAtIndex:inLine:.
 *
 * Two concrete strategies exist: GSAutoLayoutStandardManager (line parts of
 * unrelated size; expanding parts share extra space equally) and
 * GSAutoLayoutProportionalManager (line parts sized in proportion).
 */

@import <Foundation/Foundation.j>
@import "GSAutoLayoutDefaults.j"

GSAutoLayoutManagerChangedLayoutNotification = @"GSAutoLayoutManagerChangedLayoutNotification";

/* A {position, length} pair.  */
@typedef GSAutoLayoutSegmentLayout

function GSMakeSegmentLayout(aPosition, aLength)
{
    return { position: aPosition, length: aLength };
}

function GSSegmentLayoutCopy(aLayout)
{
    return { position: aLayout.position, length: aLayout.length };
}


/* Segment information.  All ivars are accessed directly by the managers.  */
@implementation GSAutoLayoutManagerSegment : CPObject
{
    float                       _minimumContentsLength;
    float                       _minBorder;
    float                       _maxBorder;
    GSAutoLayoutAlignment       _alignment;

    /* First line part occupied by the segment; recomputed on each
     * minimum layout pass.  */
    int                         _linePart;
    int                         _span;

    GSAutoLayoutSegmentLayout   _minimumLayout;
    GSAutoLayoutSegmentLayout   _layout;
    GSAutoLayoutSegmentLayout   _contentsLayout;
}

- (id)init
{
    self = [super init];

    if (self)
    {
        _minimumContentsLength = 0;
        _minBorder = 0;
        _maxBorder = 0;
        _alignment = GSAutoLayoutAlignCenter;
        _linePart = 0;
        _span = 1;
        _minimumLayout = GSMakeSegmentLayout(0, 0);
        _layout = GSMakeSegmentLayout(0, 0);
        _contentsLayout = GSMakeSegmentLayout(0, 0);
    }

    return self;
}

- (float)minimumLength
{
    return _minBorder + _minimumContentsLength + _maxBorder;
}

- (BOOL)expands
{
    return GSAutoLayoutAlignmentExpands(_alignment);
}

@end


/* Hardcoded settings for one line part.  */
@implementation GSAutoLayoutManagerLinePartInformation : CPObject
{
    float   _minimumLength;
    float   _proportion;
    BOOL    _alwaysExpands;
    BOOL    _neverExpands;
}

- (id)init
{
    self = [super init];

    if (self)
    {
        _minimumLength = 0;
        _proportion = 1;
        _alwaysExpands = NO;
        _neverExpands = NO;
    }

    return self;
}

@end


/* A line part during a layout pass.  */
@implementation GSAutoLayoutManagerLinePart : CPObject
{
    GSAutoLayoutManagerLinePartInformation  _info;
    BOOL                                    _expands;
    float                                   _proportion;
    GSAutoLayoutSegmentLayout               _minimumLayout;
    GSAutoLayoutSegmentLayout               _layout;
}

- (id)initWithInfo:(GSAutoLayoutManagerLinePartInformation)anInfo
{
    self = [super init];

    if (self)
    {
        _info = anInfo;
        _expands = NO;
        _proportion = 1;
        _minimumLayout = GSMakeSegmentLayout(0, 0);
        _layout = GSMakeSegmentLayout(0, 0);
    }

    return self;
}

@end


@implementation GSAutoLayoutManagerLine : CPObject
{
    /* The forced length of the line, or < 0 if none.  */
    float           _forcedLength;
    CPMutableArray  _segments;
}

- (id)init
{
    self = [super init];

    if (self)
    {
        _forcedLength = -1;
        _segments = [];
    }

    return self;
}

@end


@implementation GSAutoLayoutManager : CPObject
{
    /* Kept in an array (not a set) so that layout is deterministic.  */
    CPMutableArray          _lines;
    CPMutableDictionary     _linePartInformation;
    CPMutableArray          _lineParts;

    float                   _minimumLength;
    float                   _length;

    BOOL                    _needsUpdateMinimumLayout;
    BOOL                    _needsUpdateLayout;
}

- (id)init
{
    self = [super init];

    if (self)
    {
        _lines = [];
        _linePartInformation = [CPMutableDictionary dictionary];
        _lineParts = [];
        _minimumLength = 0;
        _length = 0;
        _needsUpdateMinimumLayout = NO;
        _needsUpdateLayout = NO;
    }

    return self;
}

#pragma mark - Layout

- (void)updateLayout
{
    if (_needsUpdateMinimumLayout)
    {
        if ([self internalUpdateMinimumLayout])
            _needsUpdateLayout = YES;

        _needsUpdateMinimumLayout = NO;
    }

    if (!_needsUpdateLayout)
        return;

    /* The line length is the smallest forced length, or the minimum length
     * if no line is forced.  It may be smaller than the minimum length, in
     * which case the minimum layout is used.  */
    _length = -1;

    for (var i = 0, count = _lines.length; i < count; i++)
    {
        var forcedLength = _lines[i]._forcedLength;

        if (forcedLength >= 0)
            _length = (_length < 0) ? forcedLength : Math.min(forcedLength, _length);
    }

    if (_length < 0)
        _length = _minimumLength;

    _needsUpdateLayout = NO;

    if ([self internalUpdateLayout])
    {
        [[CPNotificationCenter defaultCenter] postNotificationName:GSAutoLayoutManagerChangedLayoutNotification
                                                            object:self
                                                          userInfo:nil];
    }
}

- (void)internalUpdateLineParts
{
    var numberOfLineParts = 0;

    for (var i = 0, count = _lines.length; i < count; i++)
    {
        var segments = _lines[i]._segments,
            linePartCount = 0;

        for (var j = 0, segmentCount = segments.length; j < segmentCount; j++)
        {
            segments[j]._linePart = linePartCount;
            linePartCount += segments[j]._span;
        }

        numberOfLineParts = Math.max(linePartCount, numberOfLineParts);
    }

    _lineParts = [];

    for (var i = 0; i < numberOfLineParts; i++)
    {
        var info = [_linePartInformation objectForKey:String(i)];
        _lineParts.push([[GSAutoLayoutManagerLinePart alloc] initWithInfo:info]);
    }
}

/* Computes segment layouts (minimum or final) by summing their line parts.  */
- (void)_updateSegmentsFromLinePartsUsingKey:(CPString)aKey
{
    for (var i = 0, count = _lines.length; i < count; i++)
    {
        var segments = _lines[i]._segments;

        for (var j = 0, segmentCount = segments.length; j < segmentCount; j++)
        {
            var segment = segments[j],
                first = _lineParts[segment._linePart],
                layout = GSMakeSegmentLayout(first ? first[aKey].position : 0, 0);

            for (var k = 0; k < segment._span; k++)
            {
                var linePart = _lineParts[segment._linePart + k];

                if (linePart)
                    layout.length += linePart[aKey].length;
            }

            segment[aKey] = layout;
        }
    }
}

- (void)internalUpdateSegmentsMinimumLayoutFromLineParts
{
    [self _updateSegmentsFromLinePartsUsingKey:@"_minimumLayout"];
}

- (void)internalUpdateSegmentsLayoutFromLineParts
{
    [self _updateSegmentsFromLinePartsUsingKey:@"_layout"];

    /* Now place the contents of each segment inside it.  */
    for (var i = 0, count = _lines.length; i < count; i++)
    {
        var segments = _lines[i]._segments;

        for (var j = 0, segmentCount = segments.length; j < segmentCount; j++)
        {
            var segment = segments[j],
                s = GSSegmentLayoutCopy(segment._layout);

            switch (segment._alignment)
            {
                case GSAutoLayoutExpand:
                case GSAutoLayoutWeakExpand:
                    s.position += segment._minBorder;
                    s.length -= segment._minBorder + segment._maxBorder;
                    break;

                case GSAutoLayoutAlignMin:
                    s.position += segment._minBorder;
                    s.length = segment._minimumContentsLength;
                    break;

                case GSAutoLayoutAlignMax:
                    s.position += s.length - segment._maxBorder - segment._minimumContentsLength;
                    s.length = segment._minimumContentsLength;
                    break;

                case GSAutoLayoutAlignCenter:
                default:
                    s.position += (s.length - segment._minimumContentsLength) / 2;
                    s.length = segment._minimumContentsLength;
                    break;
            }

            s.length = Math.max(0, s.length);
            segment._contentsLayout = s;
        }
    }
}

/* Subclass responsibility; return YES if something changed.  */
- (BOOL)internalUpdateMinimumLayout
{
    return NO;
}

- (BOOL)internalUpdateLayout
{
    return NO;
}

- (void)_setNeedsUpdate
{
    _needsUpdateMinimumLayout = YES;
    _needsUpdateLayout = YES;
}

#pragma mark - Lines

/*!
    Registers a new line and returns an opaque identifier for it.  Clients
    must never inspect the identifier.
*/
- (id)addLine
{
    var line = [[GSAutoLayoutManagerLine alloc] init];

    _lines.push(line);
    [self _setNeedsUpdate];

    return line;
}

- (void)removeLine:(id)aLine
{
    var index = _lines.indexOf(aLine);

    if (index === -1)
        return;

    _lines.splice(index, 1);
    [self _setNeedsUpdate];
}

- (void)forceLength:(float)aLength ofLine:(id)aLine
{
    if (aLine._forcedLength !== aLength)
    {
        aLine._forcedLength = aLength;
        _needsUpdateLayout = YES;
    }
}

#pragma mark - Segments

- (void)insertNewSegmentAtIndex:(int)anIndex inLine:(id)aLine
{
    aLine._segments.splice(anIndex, 0, [[GSAutoLayoutManagerSegment alloc] init]);
    [self _setNeedsUpdate];
}

- (void)removeSegmentAtIndex:(int)anIndex inLine:(id)aLine
{
    aLine._segments.splice(anIndex, 1);
    [self _setNeedsUpdate];
}

- (unsigned)segmentCountInLine:(id)aLine
{
    return aLine._segments.length;
}

- (unsigned)linePartCount
{
    return _lineParts.length;
}

- (unsigned)linePartCountInLine:(id)aLine
{
    var count = 0;

    for (var i = 0; i < aLine._segments.length; i++)
        count += aLine._segments[i]._span;

    return count;
}

- (void)setMinimumLength:(float)aMinimum
               alignment:(GSAutoLayoutAlignment)anAlignment
               minBorder:(float)aMinBorder
               maxBorder:(float)aMaxBorder
                    span:(int)aSpan
        ofSegmentAtIndex:(int)anIndex
                  inLine:(id)aLine
{
    var s = aLine._segments[anIndex];

    if (!s)
    {
        CPLog.warn("GSAutoLayoutManager: no segment at index " + anIndex);
        return;
    }

    if (aSpan <= 0)
    {
        CPLog.warn("GSAutoLayoutManager: segment has non-positive span " + aSpan + ".  Ignored.");
        aSpan = s._span;
    }

    if (s._minimumContentsLength !== aMinimum || s._alignment !== anAlignment ||
        s._minBorder !== aMinBorder || s._maxBorder !== aMaxBorder || s._span !== aSpan)
    {
        s._minimumContentsLength = aMinimum;
        s._alignment = anAlignment;
        s._minBorder = aMinBorder;
        s._maxBorder = aMaxBorder;
        s._span = aSpan;
        [self _setNeedsUpdate];
    }
}

- (float)minimumLengthOfSegmentAtIndex:(int)anIndex inLine:(id)aLine
{
    return aLine._segments[anIndex]._minimumContentsLength;
}

- (GSAutoLayoutAlignment)alignmentOfSegmentAtIndex:(int)anIndex inLine:(id)aLine
{
    return aLine._segments[anIndex]._alignment;
}

- (float)minBorderOfSegmentAtIndex:(int)anIndex inLine:(id)aLine
{
    return aLine._segments[anIndex]._minBorder;
}

- (float)maxBorderOfSegmentAtIndex:(int)anIndex inLine:(id)aLine
{
    return aLine._segments[anIndex]._maxBorder;
}

- (int)spanOfSegmentAtIndex:(int)anIndex inLine:(id)aLine
{
    return aLine._segments[anIndex]._span;
}

#pragma mark - Line parts

- (void)setMinimumLength:(float)aMinimum
           alwaysExpands:(BOOL)alwaysExpands
            neverExpands:(BOOL)neverExpands
              proportion:(float)aProportion
       ofLinePartAtIndex:(int)aLinePart
{
    var info = [[GSAutoLayoutManagerLinePartInformation alloc] init];

    info._minimumLength = aMinimum;
    info._alwaysExpands = alwaysExpands;
    info._neverExpands = neverExpands;
    info._proportion = aProportion;

    [_linePartInformation setObject:info forKey:String(aLinePart)];
    [self _setNeedsUpdate];
}

- (GSAutoLayoutManagerLinePartInformation)_infoForLinePart:(int)aLinePart
{
    return [_linePartInformation objectForKey:String(aLinePart)];
}

- (float)proportionOfLinePartAtIndex:(int)aLinePart
{
    var info = [self _infoForLinePart:aLinePart];
    return info ? info._proportion : 1.0;
}

- (float)minimumLengthOfLinePartAtIndex:(int)aLinePart
{
    var info = [self _infoForLinePart:aLinePart];
    return info ? info._minimumLength : 0.0;
}

- (BOOL)alwaysExpandsOfLinePartAtIndex:(int)aLinePart
{
    var info = [self _infoForLinePart:aLinePart];
    return info ? info._alwaysExpands : NO;
}

- (BOOL)neverExpandsOfLinePartAtIndex:(int)aLinePart
{
    var info = [self _infoForLinePart:aLinePart];
    return info ? info._neverExpands : NO;
}

- (void)removeInformationOnLinePartAtIndex:(int)aLinePart
{
    var key = String(aLinePart);

    if ([_linePartInformation objectForKey:key])
    {
        [_linePartInformation removeObjectForKey:key];
        [self _setNeedsUpdate];
    }
}

- (void)removeInformationOnAllLineParts
{
    if ([_linePartInformation count])
    {
        [_linePartInformation removeAllObjects];
        [self _setNeedsUpdate];
    }
}

#pragma mark - Results

- (float)lineLength
{
    return _length;
}

- (float)minimumLineLength
{
    return _minimumLength;
}

- (GSAutoLayoutSegmentLayout)layoutOfSegmentAtIndex:(int)anIndex inLine:(id)aLine
{
    var segment = aLine._segments[anIndex];
    return segment ? GSSegmentLayoutCopy(segment._contentsLayout) : GSMakeSegmentLayout(0, 0);
}

- (GSAutoLayoutSegmentLayout)layoutOfLinePartAtIndex:(int)aLinePart
{
    var linePart = _lineParts[aLinePart];
    return linePart ? GSSegmentLayoutCopy(linePart._layout) : GSMakeSegmentLayout(0, 0);
}

@end
