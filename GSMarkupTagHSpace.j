/* -*-objc-*-
   GSMarkupTagHSpace.j - <space/>, <hspace/>, <vspace/>

   Author: Nicola Pero <n.pero@mi.flashnet.it>

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

@import "GSMarkupTagView.j"
@import "GSAutoLayoutSpace.j"
@import "GSAutoLayoutHSpace.j"

/* Expands in both directions.  */
@implementation GSMarkupTagSpace : GSMarkupTagView

+ (CPString)tagName
{
    return @"space";
}

+ (Class)platformObjectClass
{
    return [GSAutoLayoutSpace class];
}

@end

@implementation GSMarkupTagHspace : GSMarkupTagSpace

+ (CPString)tagName
{
    return @"hspace";
}

+ (Class)platformObjectClass
{
    return [GSAutoLayoutHSpace class];
}

@end

@implementation GSMarkupTagVspace : GSMarkupTagSpace

+ (CPString)tagName
{
    return @"vspace";
}

+ (Class)platformObjectClass
{
    return [GSAutoLayoutVSpace class];
}

@end
