/* -*-objc-*-
   GSMarkupTagAutoLayoutBox.j - common code of <hbox> and <vbox>

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * <hbox type="proportional"> ... </hbox>
 *
 * Per-child attributes read by the box: halign, valign, hexpand, vexpand,
 * hborder, vborder, border, proportion.
 */

@import "GSMarkupTagView.j"
@import "GSAutoLayoutBox.j"

@implementation GSMarkupTagAutoLayoutBox : GSMarkupTagView

- (id)initPlatformObject:(id)aPlatformObject
{
    aPlatformObject = [aPlatformObject init];

    if ([[_attributes objectForKey:@"type"] isEqualToString:@"proportional"])
        [aPlatformObject setBoxType:GSAutoLayoutProportionalBox];

    var content = [self tagContent];

    for (var i = 0; i < content.length; i++)
        [self _addChildTag:content[i] toBox:aPlatformObject];

    return aPlatformObject;
}

- (void)_addChildTag:(GSMarkupTagObject)aTag toBox:(GSAutoLayoutBox)aBox
{
    var view = [aTag platformObject];

    if (![view isKindOfClass:[CPView class]])
        return;

    [aBox addView:view];

    if ([aTag respondsToSelector:@selector(gsAutoLayoutHAlignment)])
    {
        var hAlignment = [aTag gsAutoLayoutHAlignment],
            vAlignment = [aTag gsAutoLayoutVAlignment];

        if (hAlignment !== GSAutoLayoutAlignmentUnset)
            [aBox setHorizontalAlignment:hAlignment forView:view];

        if (vAlignment !== GSAutoLayoutAlignmentUnset)
            [aBox setVerticalAlignment:vAlignment forView:view];
    }

    var attributes = [aTag attributes],
        border = [attributes objectForKey:@"border"],
        hBorder = parseFloat([attributes objectForKey:@"hborder"] || border),
        vBorder = parseFloat([attributes objectForKey:@"vborder"] || border),
        proportion = parseFloat([attributes objectForKey:@"proportion"]);

    if (!isNaN(hBorder))
        [aBox setHorizontalBorder:hBorder forView:view];

    if (!isNaN(vBorder))
        [aBox setVerticalBorder:vBorder forView:view];

    if (!isNaN(proportion))
        [aBox setProportion:proportion forView:view];
}

@end
