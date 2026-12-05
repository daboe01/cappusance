/* -*-objc-*-
   GSMarkupTagHbox.j - <hbox>

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

@import "GSMarkupTagAutoLayoutBox.j"
@import "GSAutoLayoutHBox.j"

@implementation GSMarkupTagHbox : GSMarkupTagAutoLayoutBox

+ (CPString)tagName
{
    return @"hbox";
}

+ (Class)platformObjectClass
{
    return [GSAutoLayoutHBox class];
}

@end
