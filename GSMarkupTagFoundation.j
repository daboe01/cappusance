/* -*-objc-*-
   GSMarkupTagFoundation.j - non-visual Foundation objects:
   <sortDescriptor>, <predicate>, <numberFormatter>, <dateFormatter>

   Author: Daniel Boehringer

   This library is free software; you can redistribute it and/or
   modify it under the terms of the GNU Library General Public
   License as published by the Free Software Foundation; either
   version 2 of the License, or (at your option) any later version.
*/

@import "GSMarkupTagObjectAdditions.j"

@implementation CPObject (FSSortDescriptorAddition)

/* Compares numerically even if the values are strings.  */
- (CPComparisonResult)compareNumericallyTo:(id)anObject
{
    var lhs = parseFloat(self),
        rhs = parseFloat(anObject);

    if (isNaN(lhs) && isNaN(rhs))
        return CPOrderedSame;

    if (isNaN(lhs) || lhs < rhs)
        return CPOrderedAscending;

    if (isNaN(rhs) || lhs > rhs)
        return CPOrderedDescending;

    return CPOrderedSame;
}

@end


/*
 * <sortDescriptor id="byName" key="name" ascending="yes"
 *                 numeric="no" selector="caseInsensitiveCompare:"/>
 */
@implementation GSMarkupTagSortDescriptor : GSMarkupTagObject

+ (CPString)tagName
{
    return @"sortDescriptor";
}

- (id)allocPlatformObject
{
    return nil;
}

- (id)initPlatformObject:(id)aPlatformObject
{
    var key = [self stringValueForAttribute:@"key"],
        ascending = [self boolValueForAttribute:@"ascending"] !== 0,
        selectorName = [_attributes objectForKey:@"selector"];

    if ([self boolValueForAttribute:@"numeric"] === 1)
        selectorName = @"compareNumericallyTo:";

    if (selectorName)
        return [CPSortDescriptor sortDescriptorWithKey:key ascending:ascending selector:CPSelectorFromString(selectorName)];

    return [CPSortDescriptor sortDescriptorWithKey:key ascending:ascending];
}

@end


/* <predicate id="active" format="active == 1"/>  */
@implementation GSMarkupTagPredicate : GSMarkupTagObject

+ (CPString)tagName
{
    return @"predicate";
}

- (id)allocPlatformObject
{
    return nil;
}

- (id)initPlatformObject:(id)aPlatformObject
{
    var format = [_attributes objectForKey:@"format"] || [self textContent];

    if (!format)
    {
        CPLog.warn("<predicate> without format");
        return nil;
    }

    return [CPPredicate predicateWithFormat:format argumentArray:nil];
}

@end


/*
 * <numberFormatter id="money" numberStyle="currency" minimumFractionDigits="2"
 *                  maximumFractionDigits="2" minimum="0" maximum="1000"/>
 * Use it with formatter="#money".
 */
@implementation GSMarkupTagNumberFormatter : GSMarkupTagObject

+ (CPString)tagName
{
    return @"numberFormatter";
}

+ (Class)platformObjectClass
{
    return [CPNumberFormatter class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"numberStyle", GSMarkupEnumAttribute, @selector(setNumberStyle:), {
            "none": GSConstant("CPNumberFormatterNoStyle"), "decimal": GSConstant("CPNumberFormatterDecimalStyle"),
            "currency": GSConstant("CPNumberFormatterCurrencyStyle"), "percent": GSConstant("CPNumberFormatterPercentStyle"),
            "scientific": GSConstant("CPNumberFormatterScientificStyle"), "spellOut": GSConstant("CPNumberFormatterSpellOutStyle") }),
        GSAttr(@"minimumFractionDigits", GSMarkupIntAttribute,   @selector(setMinimumFractionDigits:)),
        GSAttr(@"maximumFractionDigits", GSMarkupIntAttribute,   @selector(setMaximumFractionDigits:)),
        GSAttr(@"minimum",               GSMarkupFloatAttribute, @selector(setMinimum:)),
        GSAttr(@"maximum",               GSMarkupFloatAttribute, @selector(setMaximum:)),
        GSAttr(@"currencyCode",          GSMarkupStringAttribute, @selector(setCurrencyCode:)),
        GSAttr(@"locale",                GSMarkupStringAttribute, function(aFormatter, anIdentifier)
        {
            GSPerformIfResponds(aFormatter, @selector(setLocale:), [[CPLocale alloc] initWithLocaleIdentifier:anIdentifier]);
        })
    ]);
}

@end


/*
 * <dateFormatter id="day" dateFormat="dd.MM.yyyy"/>
 * <dateFormatter id="long" dateStyle="long" timeStyle="short" locale="de_DE"/>
 */
@implementation GSMarkupTagDateFormatter : GSMarkupTagObject

+ (CPString)tagName
{
    return @"dateFormatter";
}

+ (Class)platformObjectClass
{
    return [CPDateFormatter class];
}

+ (CPArray)attributeSpecs
{
    var styles = {
        "none": GSConstant("CPDateFormatterNoStyle"), "short": GSConstant("CPDateFormatterShortStyle"),
        "medium": GSConstant("CPDateFormatterMediumStyle"), "long": GSConstant("CPDateFormatterLongStyle"),
        "full": GSConstant("CPDateFormatterFullStyle")
    };

    return [super attributeSpecs].concat([
        GSAttr(@"dateFormat",   GSMarkupStringAttribute,    @selector(setDateFormat:)),
        GSAttr(@"dateStyle",    GSMarkupEnumAttribute,      @selector(setDateStyle:), styles),
        GSAttr(@"timeStyle",    GSMarkupEnumAttribute,      @selector(setTimeStyle:), styles),
        GSAttr(@"locale",       GSMarkupStringAttribute,    function(aFormatter, anIdentifier)
        {
            GSPerformIfResponds(aFormatter, @selector(setLocale:), [[CPLocale alloc] initWithLocaleIdentifier:anIdentifier]);
        })
    ]);
}

@end
