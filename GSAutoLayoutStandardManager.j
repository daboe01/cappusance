/* -*-objc-*-
   GSAutoLayoutStandardManager.j

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Date: January 2003
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance

   This library is free software; you can redistribute it and/or
   modify it under the terms of the GNU Library General Public
   License as published by the Free Software Foundation; either
   version 2 of the License, or (at your option) any later version.
*/

@import "GSAutoLayoutManager.j"

/*
 * Line parts get the size of their largest segment; extra space is shared
 * equally between line parts that expand.
 */
@implementation GSAutoLayoutStandardManager : GSAutoLayoutManager
{
    int _numberOfExpandingLineParts;
}

- (BOOL)internalUpdateMinimumLayout
{
    [self internalUpdateLineParts];

    /* 1. Hardcoded line part information.  */
    for (var i = 0; i < _lineParts.length; i++)
    {
        var linePart = _lineParts[i],
            info = linePart._info;

        if (info)
        {
            linePart._minimumLayout.length = info._minimumLength;

            if (info._alwaysExpands)
                linePart._expands = YES;
        }
    }

    /* 2. Segments spanning a single line part.  Segments with a larger span
     *    are dealt with afterwards.  */
    var specialSegments = [];

    for (var i = 0; i < _lines.length; i++)
    {
        var segments = _lines[i]._segments;

        for (var j = 0; j < segments.length; j++)
        {
            var segment = segments[j];

            if (segment._span > 1)
            {
                specialSegments.push(segment);
                continue;
            }

            var linePart = _lineParts[segment._linePart];

            linePart._minimumLayout.length = Math.max(linePart._minimumLayout.length, [segment minimumLength]);

            if ([segment expands])
                linePart._expands = YES;

            if (linePart._info && linePart._info._neverExpands)
                linePart._expands = NO;
        }
    }

    /* 3. Segments spanning multiple line parts.  */
    for (var i = 0; i < specialSegments.length; i++)
    {
        var segment = specialSegments[i],
            length = 0,
            linePartsWhichExpand = 0,
            segmentMinimumLength = [segment minimumLength];

        for (var j = 0; j < segment._span; j++)
        {
            var linePart = _lineParts[segment._linePart + j];

            length += linePart._minimumLayout.length;

            if (linePart._expands)
                linePartsWhichExpand++;
        }

        if (length < segmentMinimumLength)
        {
            /* Prefer enlarging the expanding line parts; otherwise distribute
             * the ugliness over all of them.  */
            var divisor = linePartsWhichExpand > 0 ? linePartsWhichExpand : segment._span,
                enlargeBy = (segmentMinimumLength - length) / divisor;

            for (var j = 0; j < segment._span; j++)
            {
                var linePart = _lineParts[segment._linePart + j];

                if (linePartsWhichExpand === 0 || linePart._expands)
                    linePart._minimumLayout.length += enlargeBy;
            }
        }

        if ([segment expands] && linePartsWhichExpand === 0)
        {
            for (var j = 0; j < segment._span; j++)
                _lineParts[segment._linePart + j]._expands = YES;
        }
    }

    /* 4. Positions.  */
    var position = 0;

    _numberOfExpandingLineParts = 0;

    for (var i = 0; i < _lineParts.length; i++)
    {
        var linePart = _lineParts[i];

        linePart._minimumLayout.position = position;
        position += linePart._minimumLayout.length;

        if (linePart._expands)
            _numberOfExpandingLineParts++;
    }

    _minimumLength = position;

    [self internalUpdateSegmentsMinimumLayoutFromLineParts];

    return YES;
}

- (BOOL)internalUpdateLayout
{
    var enlargeBy = 0;

    if (_length >= _minimumLength && _numberOfExpandingLineParts > 0)
        enlargeBy = (_length - _minimumLength) / _numberOfExpandingLineParts;

    var positionDrift = 0;

    for (var i = 0; i < _lineParts.length; i++)
    {
        var linePart = _lineParts[i];

        linePart._layout = GSMakeSegmentLayout(linePart._minimumLayout.position + positionDrift,
                                               linePart._minimumLayout.length);

        if (linePart._expands)
        {
            linePart._layout.length += enlargeBy;
            positionDrift += enlargeBy;
        }
    }

    [self internalUpdateSegmentsLayoutFromLineParts];

    return YES;
}

@end
