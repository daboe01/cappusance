/* -*-objc-*-
   GSMarkupTagObject.j - base class of all tags

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * A tag object holds the attributes and content of one markup element and
 * builds the corresponding "platform object" on demand:
 *
 *     platformObject = [self allocPlatformObject];
 *     platformObject = [self initPlatformObject:platformObject];
 *     [self applyAttributeSpecs:[[self class] attributeSpecs] toObject:platformObject];
 *     platformObject = [self postInitPlatformObject:platformObject];
 *
 * Simple attributes are declared with +attributeSpecs instead of being
 * parsed by hand.  Each spec is created with GSAttr(name, type, setter[,
 * values]); the setter is only called if the platform object implements it,
 * so markup degrades gracefully on older Cappuccino versions.
 */

@import <Foundation/Foundation.j>
@import "GSRenaissanceCompat.j"
@import "GSMarkupAwaker.j"
@import "GSMarkupLocalizer.j"

@typedef GSMarkupAttributeType
GSMarkupStringAttribute     = "string";
GSMarkupLocalizedAttribute  = "localized";
GSMarkupBoolAttribute       = "bool";
GSMarkupIntAttribute        = "int";
GSMarkupFloatAttribute      = "float";
GSMarkupColorAttribute      = "color";
GSMarkupFontAttribute       = "font";
GSMarkupImageAttribute      = "image";
GSMarkupSelectorAttribute   = "selector";
GSMarkupEnumAttribute       = "enum";       // values: { name: constant }
GSMarkupMaskAttribute       = "mask";       // values: { name: bit }, "a | b"
GSMarkupSizeAttribute       = "size";       // "w h" or "w,h"
GSMarkupInsetAttribute      = "inset";      // "t r b l" or a single value

/*!
    Creates an attribute spec.  aSetter may be a selector or a JS function
    (function(platformObject, value, tag)).
*/
function GSAttr(aName, aType, aSetter, someValues)
{
    return { name: aName, type: aType, setter: aSetter, values: someValues };
}


@implementation GSMarkupTagObject : CPObject
{
    CPMutableDictionary _attributes;
    CPArray             _content;
    id                  _platformObject;

    /* Translates localizable strings; may be nil.  */
    GSMarkupLocalizer   _localizer;

    /* Registers platform objects so that they get -awakeFromGSMarkup.  */
    GSMarkupAwaker      _awaker;
}

+ (CPString)tagName
{
    return nil;
}

+ (Class)platformObjectClass
{
    return Nil;
}

/*! Views and windows may be replaced by a subclass with instanceOf="MyClass".  */
+ (BOOL)useInstanceOfAttribute
{
    return NO;
}

+ (CPArray)localizableAttributes
{
    return nil;
}

/*! Declarative attributes; subclasses concatenate with super.  */
+ (CPArray)attributeSpecs
{
    return [];
}

- (id)initWithAttributes:(CPDictionary)someAttributes content:(CPArray)someContent
{
    self = [super init];

    if (self)
    {
        _attributes = someAttributes ? [CPMutableDictionary dictionaryWithDictionary:someAttributes] : [CPMutableDictionary dictionary];
        _content = someContent || [];
    }

    return self;
}

- (CPDictionary)attributes
{
    return _attributes;
}

- (CPArray)content
{
    return _content;
}

/*! The tag objects among the content (text nodes excluded).  */
- (CPArray)tagContent
{
    var result = [];

    for (var i = 0; i < _content.length; i++)
        if ([_content[i] isKindOfClass:[GSMarkupTagObject class]])
            result.push(_content[i]);

    return result;
}

/*! The text content of the tag, or nil.  */
- (CPString)textContent
{
    for (var i = 0; i < _content.length; i++)
        if ([_content[i] isKindOfClass:[CPString class]])
            return _content[i];

    return nil;
}

/*! Sets an attribute only if the markup did not specify it.  */
- (void)setDefaultValue:(CPString)aValue forAttribute:(CPString)anAttribute
{
    if ([_attributes objectForKey:anAttribute] === nil)
        [_attributes setObject:aValue forKey:anAttribute];
}

- (CPArray)localizableStrings
{
    var strings = [];

    for (var i = 0; i < _content.length; i++)
    {
        var o = _content[i];

        if ([o isKindOfClass:[GSMarkupTagObject class]])
            strings = strings.concat([o localizableStrings] || []);
        else if ([o isKindOfClass:[CPString class]])
            strings.push(o);
    }

    var localizable = [[self class] localizableAttributes] || [];

    for (var i = 0; i < localizable.length; i++)
    {
        var value = [_attributes objectForKey:localizable[i]];

        if (value !== nil)
            strings.push(value);
    }

    return strings;
}

#pragma mark - Awaker & localizer

- (void)setAwaker:(GSMarkupAwaker)anAwaker
{
    _awaker = anAwaker;
    [[self tagContent] makeObjectsPerformSelector:@selector(setAwaker:) withObject:anAwaker];
}

- (void)setLocalizer:(GSMarkupLocalizer)aLocalizer
{
    _localizer = aLocalizer;
    [[self tagContent] makeObjectsPerformSelector:@selector(setLocalizer:) withObject:aLocalizer];
}

- (CPString)localizedStringValueForAttribute:(CPString)anAttribute
{
    var value = [_attributes objectForKey:anAttribute];

    if (value === nil || value === undefined)
        return nil;

    return _localizer ? [_localizer localizeString:value] : value;
}

- (CPString)localizedString:(CPString)aString
{
    return _localizer ? [_localizer localizeString:aString] : aString;
}

#pragma mark - Platform object

- (void)setPlatformObject:(id)anObject
{
    if (_platformObject === anObject)
        return;

    if (_platformObject)
        [_awaker deregisterObject:_platformObject];

    _platformObject = anObject;

    if (anObject)
        [_awaker registerObject:anObject];
}

- (id)platformObject
{
    if (!_platformObject)
    {
        var platformObject = [self allocPlatformObject];

        platformObject = [self initPlatformObject:platformObject];

        if (platformObject)
            [self applyAttributeSpecs:[[self class] attributeSpecs] toObject:platformObject];

        platformObject = [self postInitPlatformObject:platformObject];

        [self setPlatformObject:platformObject];
    }

    return _platformObject;
}

/*!
    Used by container tags that create the platform object themselves (e.g.
    a popup button creates its items): runs the normal initialisation on
    anObject and adopts it as this tag's platform object.
*/
- (id)adoptPlatformObject:(id)anObject
{
    var platformObject = [self initPlatformObject:anObject];

    if (platformObject)
        [self applyAttributeSpecs:[[self class] attributeSpecs] toObject:platformObject];

    platformObject = [self postInitPlatformObject:platformObject];

    [self setPlatformObject:platformObject];

    return platformObject;
}

- (id)allocPlatformObject
{
    var platformObjectClass = [[self class] platformObjectClass];

    if ([[self class] useInstanceOfAttribute])
    {
        var className = [_attributes objectForKey:@"instanceOf"];

        if (className)
        {
            var customClass = CPClassFromString(className);

            if (!customClass)
                CPLog.warn("<" + [[self class] tagName] + ">: unknown class '" + className + "' in instanceOf");
            else if (!platformObjectClass || [customClass isSubclassOfClass:platformObjectClass])
                platformObjectClass = customClass;
            else
                CPLog.warn("<" + [[self class] tagName] + ">: " + className + " is not a subclass of " + CPStringFromClass(platformObjectClass));
        }
    }

    return platformObjectClass ? [platformObjectClass alloc] : nil;
}

- (id)initPlatformObject:(id)aPlatformObject
{
    return [aPlatformObject init];
}

- (id)postInitPlatformObject:(id)aPlatformObject
{
    return aPlatformObject;
}

#pragma mark - Declarative attributes

- (id)valueForAttributeSpec:(Object)aSpec
{
    var name = aSpec.name;

    if ([_attributes objectForKey:name] === nil)
        return nil;

    switch (aSpec.type)
    {
        case GSMarkupLocalizedAttribute:
            return [self localizedStringValueForAttribute:name];

        case GSMarkupBoolAttribute:
            var flag = [self boolValueForAttribute:name];
            return flag === -1 ? nil : (flag === 1);

        case GSMarkupIntAttribute:
            var i = parseInt([_attributes objectForKey:name], 10);
            return isNaN(i) ? nil : i;

        case GSMarkupFloatAttribute:
            var f = parseFloat([_attributes objectForKey:name]);
            return isNaN(f) ? nil : f;

        case GSMarkupColorAttribute:
            return [self colorValueForAttribute:name];

        case GSMarkupFontAttribute:
            return [self fontValueForAttribute:name];

        case GSMarkupImageAttribute:
            return [self imageValueForAttribute:name];

        case GSMarkupSelectorAttribute:
            return CPSelectorFromString([_attributes objectForKey:name]);

        case GSMarkupEnumAttribute:
            return [self enumValueForAttribute:name values:aSpec.values];

        case GSMarkupMaskAttribute:
            return [self maskValueForAttribute:name values:aSpec.values];

        case GSMarkupSizeAttribute:
            return [self sizeValueForAttribute:name];

        case GSMarkupInsetAttribute:
            return [self insetValueForAttribute:name];

        case GSMarkupStringAttribute:
        default:
            return [_attributes objectForKey:name];
    }
}

- (void)applyAttributeSpecs:(CPArray)someSpecs toObject:(id)anObject
{
    for (var i = 0; i < someSpecs.length; i++)
    {
        var spec = someSpecs[i],
            value = [self valueForAttributeSpec:spec];

        if (value === nil || value === undefined)
            continue;

        if (typeof spec.setter === "function")
            spec.setter(anObject, value, self);
        else if ([anObject respondsToSelector:spec.setter])
            [anObject performSelector:spec.setter withObject:value];
        else
            CPLog.debug("<" + [[self class] tagName] + ">: " + CPStringFromClass([anObject class]) + " ignores attribute '" + spec.name + "'");
    }
}

- (CPString)description
{
    return [CPString stringWithFormat:@"%@\nattributes = %@\ncontent = %@\nplatformObject = %@",
            [super description], [_attributes description], [_content description], [_platformObject description]];
}

@end
