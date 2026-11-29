/* -*-objc-*-
   GSMarkupLocalizer.j - translates strings found in markup files

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

@import <Foundation/Foundation.j>

@implementation GSMarkupLocalizer : CPObject
{
    CPBundle    _bundle @accessors(readonly, property=bundle);
    CPString    _table  @accessors(readonly, property=table);
}

- (id)initWithTable:(CPString)aTable bundle:(CPBundle)aBundle
{
    self = [super init];

    if (self)
    {
        _bundle = aBundle || [CPBundle mainBundle];
        _table = aTable;
    }

    return self;
}

- (CPString)_lookup:(CPString)aString table:(CPString)aTable
{
    try
    {
        var result = [_bundle localizedStringForKey:aString value:aString table:aTable];
        return (result === nil || result === undefined || result === "") ? aString : result;
    }
    catch (e)
    {
        /* Bundles without localization tables may raise.  */
        return aString;
    }
}

/*!
    Looks the string up in the markup's own table first and falls back to
    Localizable.strings.  Strings not found anywhere are returned unchanged.
*/
- (CPString)localizeString:(CPString)aString
{
    if (!aString || ![aString isKindOfClass:[CPString class]])
        return aString;

    var localized = aString;

    if (_table)
        localized = [self _lookup:aString table:_table];

    if (localized === aString)
        localized = [self _lookup:aString table:nil];

    return localized;
}

@end
