/* -*-objc-*-
   GSAutoLayoutSpace.j - an invisible view that absorbs extra space

   Copyright (C) 2008 Free Software Foundation, Inc.
   Author: Nicola Pero <nicola.pero@meta-innovation.com>

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

@import <AppKit/CPView.j>
@import "GSAutoLayoutDefaults.j"

@implementation GSAutoLayoutSpace : CPView

- (GSAutoLayoutAlignment)autolayoutDefaultHorizontalAlignment
{
    return GSAutoLayoutWeakExpand;
}

- (GSAutoLayoutAlignment)autolayoutDefaultVerticalAlignment
{
    return GSAutoLayoutWeakExpand;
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
    [self setFrameSize:CGSizeMakeZero()];
}

- (CGSize)minimumSizeForContent
{
    return CGSizeMakeZero();
}

@end
