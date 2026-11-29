/* -*-objc-*-
   CPViewSize.j - minimum size computation for views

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


@implementation CPView (sizeToContent)

/*
 * A generic view has no idea what its content is: we trust that whoever
 * set it up sized it correctly, so the current size is the minimum size.
 */
- (void)sizeToFitContent
{
}

- (CGSize)minimumSizeForContent
{
    var oldFrame = [self frame];

    [self sizeToFitContent];

    var minimumSize = CGSizeMakeCopy([self frameSize]);

    [self setFrame:oldFrame];

    return minimumSize;
}

@end


@implementation CPControl (sizeToContent)

- (void)sizeToFitContent
{
    if ([self respondsToSelector:@selector(sizeToFit)])
        [self sizeToFit];
}

@end


/*
 * CPBox -sizeToFit sizes to its content view.  To give a box content a
 * hardcoded size that is not its minimum, wrap the content in an hbox/vbox.
 */
@implementation CPBox (sizeToContent)

- (void)sizeToFitContent
{
    [self sizeToFit];
}

@end


/* Just big enough to show all subviews plus the dividers.  */
@implementation CPSplitView (sizeToContent)

- (void)sizeToFitContent
{
    var subviews = [self subviews],
        count = [subviews count],
        newSize = CGSizeMakeZero();

    if (count === 0)
    {
        [self setFrameSize:newSize];
        return;
    }

    var isVertical = [self isVertical];

    for (var i = 0; i < count; i++)
    {
        var size = [subviews[i] frameSize];

        if (isVertical)
        {
            newSize.width += size.width;
            newSize.height = MAX(newSize.height, size.height);
        }
        else
        {
            newSize.height += size.height;
            newSize.width = MAX(newSize.width, size.width);
        }
    }

    var dividers = [self dividerThickness] * (count - 1);

    if (isVertical)
        newSize.width += dividers;
    else
        newSize.height += dividers;

    [self setFrameSize:newSize];
}

@end


/* Text fields should get a reasonable size even when empty.  */
@implementation CPTextField (sizeToContent)

- (void)sizeToFitContent
{
    var stringValue = [self stringValue];

    if (!stringValue || [stringValue length] === 0)
    {
        [self setStringValue:@"Nicola"];
        [self sizeToFit];
        [self setStringValue:@""];
    }
    else
        [self sizeToFit];
}

@end


/* Only meaningful right after the image has been set.  */
@implementation CPImageView (sizeToContent)

- (void)sizeToFitContent
{
    var image = [self image];

    if (image && [image size])
        [self setFrameSize:[image size]];
}

@end


/* Roughly Gorm's default colour well size.  */
@implementation CPColorWell (sizeToContent)

- (void)sizeToFitContent
{
    [self setFrameSize:[self minimumSizeForContent]];
}

- (CGSize)minimumSizeForContent
{
    return CGSizeMake(52, 30);
}

@end
