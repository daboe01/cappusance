/* -*-objc-*-
   GSAutoLayoutDefaults.j

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Date: January 2003
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance

   This library is free software; you can redistribute it and/or
   modify it under the terms of the GNU Library General Public
   License as published by the Free Software Foundation; either
   version 2 of the License, or (at your option) any later version.
*/

@import <AppKit/AppKit.j>
@import "GSRenaissanceCompat.j"

@typedef GSAutoLayoutAlignment
GSAutoLayoutExpand      = 0;
GSAutoLayoutWeakExpand  = 1;
GSAutoLayoutAlignMin    = 2;    // left in hboxes, top in vboxes (flipped coordinates)
GSAutoLayoutAlignCenter = 3;
GSAutoLayoutAlignMax    = 4;    // right in hboxes, bottom in vboxes

/* Returned by tags when the markup specifies no alignment.  */
GSAutoLayoutAlignmentUnset = 255;

@typedef GSAutoLayoutBoxType
GSAutoLayoutStandardBox     = 0;
GSAutoLayoutProportionalBox = 1;

function GSAutoLayoutAlignmentExpands(anAlignment)
{
    return anAlignment === GSAutoLayoutExpand || anAlignment === GSAutoLayoutWeakExpand;
}


@implementation CPView (AutoLayoutDefaults)

- (GSAutoLayoutAlignment)autolayoutDefaultHorizontalAlignment
{
    return GSAutoLayoutAlignCenter;
}

- (GSAutoLayoutAlignment)autolayoutDefaultVerticalAlignment
{
    return GSAutoLayoutAlignCenter;
}

- (float)autolayoutDefaultHorizontalBorder
{
    return 4;
}

- (float)autolayoutDefaultVerticalBorder
{
    return 4;
}

@end


@implementation CPTextField (AutoLayoutDefaults)

- (GSAutoLayoutAlignment)autolayoutDefaultVerticalAlignment
{
    return GSAutoLayoutAlignMin;
}

@end


/* Views that show "more" when they get bigger: expand in both directions.  */

@implementation CPScrollView (AutoLayoutDefaults)
- (GSAutoLayoutAlignment)autolayoutDefaultHorizontalAlignment { return GSAutoLayoutExpand; }
- (GSAutoLayoutAlignment)autolayoutDefaultVerticalAlignment { return GSAutoLayoutExpand; }
@end

@implementation CPSplitView (AutoLayoutDefaults)
- (GSAutoLayoutAlignment)autolayoutDefaultHorizontalAlignment { return GSAutoLayoutExpand; }
- (GSAutoLayoutAlignment)autolayoutDefaultVerticalAlignment { return GSAutoLayoutExpand; }
@end

@implementation CPTabView (AutoLayoutDefaults)
- (GSAutoLayoutAlignment)autolayoutDefaultHorizontalAlignment { return GSAutoLayoutExpand; }
- (GSAutoLayoutAlignment)autolayoutDefaultVerticalAlignment { return GSAutoLayoutExpand; }
@end

@implementation CPCollectionView (AutoLayoutDefaults)
- (GSAutoLayoutAlignment)autolayoutDefaultHorizontalAlignment { return GSAutoLayoutExpand; }
- (GSAutoLayoutAlignment)autolayoutDefaultVerticalAlignment { return GSAutoLayoutExpand; }
@end

@implementation CPWebView (AutoLayoutDefaults)
- (GSAutoLayoutAlignment)autolayoutDefaultHorizontalAlignment { return GSAutoLayoutExpand; }
- (GSAutoLayoutAlignment)autolayoutDefaultVerticalAlignment { return GSAutoLayoutExpand; }
@end

@implementation CPBrowser (AutoLayoutDefaults)
- (GSAutoLayoutAlignment)autolayoutDefaultHorizontalAlignment { return GSAutoLayoutExpand; }
- (GSAutoLayoutAlignment)autolayoutDefaultVerticalAlignment { return GSAutoLayoutExpand; }
@end

@implementation CPTextView (AutoLayoutDefaults)
- (GSAutoLayoutAlignment)autolayoutDefaultHorizontalAlignment { return GSAutoLayoutExpand; }
- (GSAutoLayoutAlignment)autolayoutDefaultVerticalAlignment { return GSAutoLayoutExpand; }
@end

/* Bars: expand horizontally only.  */

@implementation CPButtonBar (AutoLayoutDefaults)
- (GSAutoLayoutAlignment)autolayoutDefaultHorizontalAlignment { return GSAutoLayoutExpand; }
@end

@implementation CPRuleEditor (AutoLayoutDefaults)
- (GSAutoLayoutAlignment)autolayoutDefaultHorizontalAlignment { return GSAutoLayoutExpand; }
@end


/* A box expands if its content expands, otherwise it is centred.  */
@implementation CPBox (AutoLayoutDefaults)

- (GSAutoLayoutAlignment)autolayoutDefaultHorizontalAlignment
{
    var flag = [[self contentView] autolayoutDefaultHorizontalAlignment];
    return GSAutoLayoutAlignmentExpands(flag) ? flag : GSAutoLayoutAlignCenter;
}

- (GSAutoLayoutAlignment)autolayoutDefaultVerticalAlignment
{
    var flag = [[self contentView] autolayoutDefaultVerticalAlignment];
    return GSAutoLayoutAlignmentExpands(flag) ? flag : GSAutoLayoutAlignCenter;
}

@end


/*
 * Rounded push buttons draw their own visual padding inside their frame;
 * giving them the default border on top would space them too far apart.
 */
@implementation CPButton (AutoLayoutDefaults)

- (BOOL)_gsIsPushButton
{
    return [self isBordered] && [self bezelStyle] == CPRoundedBezelStyle;
}

- (float)autolayoutDefaultHorizontalBorder
{
    return [self _gsIsPushButton] ? 0 : 4;
}

- (float)autolayoutDefaultVerticalBorder
{
    return [self _gsIsPushButton] ? 1 : 4;
}

@end


@implementation CPView (DisplayAutoLayoutContainers)

- (void)setDisplayAutoLayoutContainers:(BOOL)flag
{
    [[self subviews] makeObjectsPerformSelector:@selector(setDisplayAutoLayoutContainers:) withObject:flag];
}

@end

@implementation CPWindow (DisplayAutoLayoutContainers)

- (void)setDisplayAutoLayoutContainers:(BOOL)flag
{
    [[self contentView] setDisplayAutoLayoutContainers:flag];
}

@end
