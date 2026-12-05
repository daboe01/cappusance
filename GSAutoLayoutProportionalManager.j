/* -*-objc-*-
   GSAutoLayoutProportionalManager.j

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
 * All line parts are sized in proportion to their `proportion' (1 by
 * default): a line part with proportion 2 is twice as big as one with 1.
 */
@implementation GSAutoLayoutProportionalManager : GSAutoLayoutManager
{
    float _minimumLayoutUnit;
    float _layoutUnit;
}

- (float)_totalProportion
{
    var total = 0;

    for (var i = 0; i < _lineParts.length; i++)
        total += _lineParts[i]._proportion;

    return total;
}

- (BOOL)internalUpdateMinimumLayout
{
    _minimumLayoutUnit = 0;

    [self internalUpdateLineParts];

    /* Line part proportions and hardcoded minimum lengths.  */
    for (var i = 0; i < _lineParts.length; i++)
    {
        var linePart = _lineParts[i],
            info = linePart._info;

        linePart._proportion = 1.0;

        if (!info)
            continue;

        if (info._proportion > 0)
        {
            linePart._proportion = info._proportion;
            _minimumLayoutUnit = Math.max(_minimumLayoutUnit, info._minimumLength / info._proportion);
        }
        else
            CPLog.warn("GSAutoLayoutProportionalManager: line part has non-positive proportion " + info._proportion + ".  Ignored.");
    }

    /* Segments.  */
    for (var i = 0; i < _lines.length; i++)
    {
        var segments = _lines[i]._segments;

        for (var j = 0; j < segments.length; j++)
        {
            var segment = segments[j],
                proportion = 0;

            for (var k = 0; k < segment._span; k++)
                proportion += _lineParts[segment._linePart + k]._proportion;

            if (proportion > 0)
                _minimumLayoutUnit = Math.max(_minimumLayoutUnit, [segment minimumLength] / proportion);
        }
    }

    var position = 0;

    for (var i = 0; i < _lineParts.length; i++)
    {
        var linePart = _lineParts[i];

        linePart._minimumLayout = GSMakeSegmentLayout(position, _minimumLayoutUnit * linePart._proportion);
        position += linePart._minimumLayout.length;
    }

    _minimumLength = position;

    [self internalUpdateSegmentsMinimumLayoutFromLineParts];

    return YES;
}

- (BOOL)internalUpdateLayout
{
    if (_length < _minimumLength)
        _layoutUnit = _minimumLayoutUnit;
    else if (_minimumLength !== 0)
        _layoutUnit = (_length * _minimumLayoutUnit) / _minimumLength;
    else
    {
        /* Only empty spaces (e.g. a lone <hspace/>): divide evenly.  */
        var total = [self _totalProportion];
        _layoutUnit = total !== 0 ? _length / total : 0;
    }

    var position = 0;

    for (var i = 0; i < _lineParts.length; i++)
    {
        var linePart = _lineParts[i];

        linePart._layout = GSMakeSegmentLayout(position, _layoutUnit * linePart._proportion);
        position += linePart._layout.length;
    }

    [self internalUpdateSegmentsLayoutFromLineParts];

    return YES;
}

@end
