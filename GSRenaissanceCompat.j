/*
 * GSRenaissanceCompat.j
 *
 * Legacy globals that earlier Cappusance versions leaked into the global
 * namespace.  New code should use the CG* equivalents; these remain so that
 * existing applications keep working.
 *
 * This library is free software; you can redistribute it and/or modify it
 * under the terms of the GNU Library General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or (at your
 * option) any later version.
 */

@import <Foundation/Foundation.j>
@import <AppKit/AppKit.j>

if (typeof CPZeroRect === "undefined")
    CPZeroRect = CGRectMakeZero();

function CPEqualRects(aRect, bRect)
{
    return CGRectEqualToRect(aRect, bRect);
}

/*!
    Calls aSetter on anObject with aValue, but only if anObject implements it.
    Used throughout the tag library so that markup written for one Cappuccino
    version degrades gracefully on another.
*/
function GSPerformIfResponds(anObject, aSelector, aValue)
{
    if (anObject && [anObject respondsToSelector:aSelector])
    {
        [anObject performSelector:aSelector withObject:aValue];
        return YES;
    }

    return NO;
}

/*!
    Splits "object.key.path" into [objectName, keyPath].  keyPath is nil when
    the string contains no dot.
*/
function GSSplitObjectPath(aString)
{
    if (!aString)
        return [nil, nil];

    var dot = aString.indexOf(".");

    if (dot === -1)
        return [aString, nil];

    return [aString.substring(0, dot), aString.substring(dot + 1)];
}

/*!
    Returns the value of the first of the given global constant names that
    is defined in the running Cappuccino version (constant names changed
    between versions, e.g. CPScaleNone / CPImageScaleNone).
*/
function GSConstant()
{
    var globalObject = (typeof window !== "undefined") ? window : this;

    for (var i = 0; i < arguments.length; i++)
    {
        var value = globalObject[arguments[i]];

        if (value !== undefined)
            return value;
    }

    return undefined;
}
