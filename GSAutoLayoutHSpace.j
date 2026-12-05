/* -*-objc-*-
   GSAutoLayoutHSpace.j - <hspace/> and <vspace/>

   Copyright (C) 2002 - 2008 Free Software Foundation, Inc.
   Author: Nicola Pero <nicola.pero@meta-innovation.com>

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

@import "GSAutoLayoutSpace.j"

/* Expands horizontally only.  */
@implementation GSAutoLayoutHSpace : GSAutoLayoutSpace

- (GSAutoLayoutAlignment)autolayoutDefaultVerticalAlignment
{
    return GSAutoLayoutAlignCenter;
}

@end

/* Expands vertically only.  */
@implementation GSAutoLayoutVSpace : GSAutoLayoutSpace

- (GSAutoLayoutAlignment)autolayoutDefaultHorizontalAlignment
{
    return GSAutoLayoutAlignCenter;
}

@end
