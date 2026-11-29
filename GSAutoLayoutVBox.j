/* -*-objc-*-
   GSAutoLayoutVBox.j - lays out views top to bottom

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

@import "GSAutoLayoutBox.j"

@implementation GSAutoLayoutVBox : GSAutoLayoutBox

+ (BOOL)isVertical
{
    return YES;
}

@end
