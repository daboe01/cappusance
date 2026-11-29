/* -*-objc-*-
   GSAutoLayoutHBox.j - lays out views left to right

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

@import "GSAutoLayoutBox.j"

@implementation GSAutoLayoutHBox : GSAutoLayoutBox

+ (BOOL)isVertical
{
    return NO;
}

@end
