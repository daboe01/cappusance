/* -*-objc-*-
   GSMarkupAwaker.j - sends -awakeFromGSMarkup to decoded objects

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

@import <Foundation/Foundation.j>

@implementation GSMarkupAwaker : CPObject
{
    /* Ordered, so that objects are awoken in the order they were decoded.  */
    CPMutableArray  _objects;
}

- (id)init
{
    self = [super init];

    if (self)
        _objects = [];

    return self;
}

- (void)registerObject:(id)anObject
{
    if (anObject && _objects.indexOf(anObject) === -1)
        _objects.push(anObject);
}

- (void)deregisterObject:(id)anObject
{
    var index = _objects.indexOf(anObject);

    if (index !== -1)
        _objects.splice(index, 1);
}

- (void)awakeObjects
{
    /* Copy: an awakening object may load further markup.  */
    var objects = _objects.slice();

    for (var i = 0; i < objects.length; i++)
    {
        var object = objects[i];

        if ([object respondsToSelector:@selector(awakeFromGSMarkup)])
            [object awakeFromGSMarkup];
    }
}

@end
