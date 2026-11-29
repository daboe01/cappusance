/* -*-objc-*-
   GSMarkupTagPopUpButtonItem.j - <popUpButtonItem>

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * <popUpButtonItem title="Red" tag="1" action="..." keyEquivalent="r"
 *                  image="..." enabled="no" representedObject="red"/>
 *
 * The enclosing popup button creates the menu item (with the title) and
 * hands it to this tag; everything else is set like for <menuItem>.
 */

@import "GSMarkupTagMenuItem.j"

@implementation GSMarkupTagPopUpButtonItem : GSMarkupTagMenuItem

+ (CPString)tagName
{
    return @"popUpButtonItem";
}

/* Never created on its own.  */
- (id)allocPlatformObject
{
    return nil;
}

- (id)initPlatformObject:(id)aPlatformObject
{
    if (!aPlatformObject)
        return nil;

    var action = [self _action];

    if (action)
        [aPlatformObject setAction:action];

    var keyEquivalent = [_attributes objectForKey:@"keyEquivalent"];

    if (keyEquivalent)
        [aPlatformObject setKeyEquivalent:keyEquivalent];

    return aPlatformObject;
}

@end
