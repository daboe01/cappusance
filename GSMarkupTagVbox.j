/* -*-objc-*-
   GSMarkupTagVbox.j - <vbox>, laid out top to bottom in markup order

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

@import "GSMarkupTagAutoLayoutBox.j"
@import "GSAutoLayoutVBox.j"

@implementation GSMarkupTagVbox : GSMarkupTagAutoLayoutBox

+ (CPString)tagName
{
    return @"vbox";
}

+ (Class)platformObjectClass
{
    return [GSAutoLayoutVBox class];
}

@end
