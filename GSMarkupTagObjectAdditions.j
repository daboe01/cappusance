/* -*-objc-*-
   GSMarkupTagObjectAdditions.j - typed attribute parsing

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

@import "GSMarkupTagObject.j"

/* Relative font sizes understood by font="...".  */
var GSFontSizeWords = {
    "tiny": 0.5,    "Tiny": 0.334,
    "small": 0.8,   "Small": 0.667,
    "medium": 1.0,
    "big": 1.25,    "Big": 1.5,
    "huge": 2.0,    "Huge": 3.0
};

function GSHexToColor(aHex)
{
    var hex = aHex;

    if (hex.length === 3 || hex.length === 4)
        hex = hex.replace(/(.)/g, "$1$1");

    if (!/^[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(hex))
        return nil;

    var r = parseInt(hex.substring(0, 2), 16) / 255.0,
        g = parseInt(hex.substring(2, 4), 16) / 255.0,
        b = parseInt(hex.substring(4, 6), 16) / 255.0,
        a = hex.length === 8 ? parseInt(hex.substring(6, 8), 16) / 255.0 : 1.0;

    return [CPColor colorWithCalibratedRed:r green:g blue:b alpha:a];
}

/*!
    Parses a colour: a CPColor class method name without "Color" ("red",
    "lightGray", "clear"), a hex code with or without "#" (RGB, RGBA, RRGGBB,
    RRGGBBAA) or a CSS colour ("rgba(0,0,0,0.5)").
*/
function GSColorFromString(aString)
{
    if (!aString || ![aString length])
        return nil;

    var value = [aString stringByTrimmingCharactersInSet:[CPCharacterSet whitespaceCharacterSet]],
        clean = [value hasPrefix:@"#"] ? [value substringFromIndex:1] : value,
        selector = CPSelectorFromString(clean + "Color");

    if (/^[A-Za-z]+$/.test(clean) && [CPColor respondsToSelector:selector])
        return [CPColor performSelector:selector];

    var color = GSHexToColor(clean);

    if (color)
        return color;

    if (/^(rgb|hsl)a?\(/i.test(value) && [CPColor respondsToSelector:@selector(colorWithCSSString:)])
        return [CPColor colorWithCSSString:value];

    return nil;
}


@implementation GSMarkupTagObject (TagLibraryAdditions)

#pragma mark - Scalars

/*! 1 for yes/true/on/1, 0 for no/false/off/0, -1 if unset or unrecognised.  */
- (int)boolValueForAttribute:(CPString)anAttribute
{
    var value = [_attributes objectForKey:anAttribute];

    if (value === nil || value === undefined)
        return -1;

    value = String(value).toLowerCase();

    if (value === "y" || value === "yes" || value === "true" || value === "on" || value === "1")
        return 1;

    if (value === "n" || value === "no" || value === "false" || value === "off" || value === "0")
        return 0;

    return -1;
}

/*! Returns 0 when the attribute is missing or not a number.  */
- (int)intValueForAttribute:(CPString)anAttribute
{
    var value = parseInt([_attributes objectForKey:anAttribute], 10);
    return isNaN(value) ? 0 : value;
}

- (float)floatValueForAttribute:(CPString)anAttribute
{
    var value = parseFloat([_attributes objectForKey:anAttribute]);
    return isNaN(value) ? 0 : value;
}

- (CPString)stringValueForAttribute:(CPString)anAttribute
{
    return [_attributes objectForKey:anAttribute];
}

- (CGSize)sizeValueForAttribute:(CPString)anAttribute
{
    var value = [_attributes objectForKey:anAttribute];

    if (!value)
        return nil;

    var parts = String(value).split(/[\s,x]+/);

    if (parts.length < 2)
        return nil;

    var w = parseFloat(parts[0]),
        h = parseFloat(parts[1]);

    return (isNaN(w) || isNaN(h)) ? nil : CGSizeMake(w, h);
}

/*! "t r b l" (CSS order) or a single value for all four edges.  */
- (CGInset)insetValueForAttribute:(CPString)anAttribute
{
    var value = [_attributes objectForKey:anAttribute];

    if (value === nil)
        return nil;

    var parts = String(value).split(/[\s,]+/).map(parseFloat);

    if (parts.some(isNaN))
        return nil;

    if (parts.length === 1)
        return CGInsetMake(parts[0], parts[0], parts[0], parts[0]);

    if (parts.length === 2)
        return CGInsetMake(parts[0], parts[1], parts[0], parts[1]);

    if (parts.length === 4)
        return CGInsetMake(parts[0], parts[1], parts[2], parts[3]);

    return nil;
}

/*! Maps a symbolic value through a JS object; logs unknown values.  */
- (id)enumValueForAttribute:(CPString)anAttribute values:(Object)someValues
{
    var value = [_attributes objectForKey:anAttribute];

    if (value === nil)
        return nil;

    if (someValues && someValues.hasOwnProperty(value))
        return someValues[value];

    var number = parseInt(value, 10);

    if (!isNaN(number) && String(number) === String(value))
        return number;

    CPLog.warn("<" + [[self class] tagName] + ">: unknown value '" + value + "' for attribute '" + anAttribute + "'");

    return nil;
}

/*! "a | b | c" with names mapped through a JS object.  */
- (int)maskValueForAttribute:(CPString)anAttribute values:(Object)someValues
{
    var value = [_attributes objectForKey:anAttribute];

    if (value === nil)
        return nil;

    var tokens = String(value).split("|"),
        mask = 0;

    for (var i = 0; i < tokens.length; i++)
    {
        var token = tokens[i].replace(/^\s+|\s+$/g, "");

        if (!token.length)
            continue;

        if (someValues && someValues.hasOwnProperty(token) && someValues[token] !== undefined)
            mask |= someValues[token];
        else
            CPLog.warn("<" + [[self class] tagName] + ">: unknown value '" + token + "' for attribute '" + anAttribute + "'.  Ignored.");
    }

    return mask;
}

/*! Legacy API; dictionary values are CPNumbers.  */
- (int)integerMaskValueForAttribute:(CPString)anAttribute withMaskValuesDictionary:(CPDictionary)aDictionary
{
    var values = {},
        keys = [aDictionary allKeys];

    for (var i = 0; i < keys.length; i++)
        values[keys[i]] = [[aDictionary objectForKey:keys[i]] intValue];

    return [self maskValueForAttribute:anAttribute values:values] || 0;
}

#pragma mark - Colours, fonts, images

- (CPColor)colorValueForAttribute:(CPString)anAttribute
{
    var value = [_attributes objectForKey:anAttribute],
        color = GSColorFromString(value);

    if (value && !color)
        CPLog.warn("<" + [[self class] tagName] + ">: cannot parse colour '" + value + "' for attribute '" + anAttribute + "'");

    return color;
}

/*!
    Parses a font specification made of space separated tokens:

    - "system" (default) or "bold"/"boldSystem"
    - a relative size: tiny, small, medium, big, huge (capitalised = more)
    - a number: >= 6 is an absolute point size, < 6 a size factor
    - anything else is a font family name, e.g. font="Helvetica bold 14"

    The legacy attributes "fontSize" and "size" (used by <label>) give an
    absolute point size.
*/
- (CPFont)fontValueForAttribute:(CPString)anAttribute
{
    var value = [_attributes objectForKey:anAttribute],
        sizeAttribute = [_attributes objectForKey:@"fontSize"] || [_attributes objectForKey:@"size"];

    if (!value && !(anAttribute === @"font" && sizeAttribute))
        return nil;

    var baseSize = [CPFont respondsToSelector:@selector(systemFontSize)] ? [CPFont systemFontSize] : 12,
        pointSize = baseSize,
        factor = 1.0,
        bold = NO,
        italic = NO,
        family = nil,
        tokens = value ? String(value).split(/\s+/) : [];

    for (var i = 0; i < tokens.length; i++)
    {
        var token = tokens[i];

        if (!token.length)
            continue;

        if (GSFontSizeWords.hasOwnProperty(token))
            factor = GSFontSizeWords[token];
        else if (token === "bold" || token === "boldSystem" || token === "boldSystemFont")
            bold = YES;
        else if (token === "italic")
            italic = YES;
        else if (/^(system|systemFont|label|user|userFixedPitch|message|menu|title|toolTips|controlContent)$/.test(token))
            ; /* the system font */
        else if (/^[0-9.]+$/.test(token))
        {
            var number = parseFloat(token);

            if (number >= 6)
                pointSize = number;
            else if (number > 0)
                factor = number;
        }
        else
            family = family ? family + " " + token : token;
    }

    if (anAttribute === @"font" && sizeAttribute && !isNaN(parseFloat(sizeAttribute)))
        pointSize = parseFloat(sizeAttribute);

    pointSize *= factor;

    if (family)
    {
        if (bold)
            return [CPFont boldFontWithName:family size:pointSize italic:italic];

        return [CPFont fontWithName:family size:pointSize italic:italic];
    }

    return bold ? [CPFont boldSystemFontOfSize:pointSize] : [CPFont systemFontOfSize:pointSize];
}

/*!
    Parses an image reference:

    - "icon:name" or "icon:name:24" for a Material icon,
    - a URL or a path ("images/logo.png"), resolved against the resources,
    - otherwise a named image ([CPImage imageNamed:]).
*/
- (CPImage)imageValueForAttribute:(CPString)anAttribute
{
    var value = [_attributes objectForKey:anAttribute];

    if (!value)
        return nil;

    if ([value hasPrefix:@"icon:"])
    {
        var parts = value.split(":"),
            size = parts.length > 2 ? parseFloat(parts[2]) : 16;

        if ([CPImage respondsToSelector:@selector(imageWithIconNamed:size:)])
            return [CPImage imageWithIconNamed:parts[1] size:CGSizeMake(size, size)];

        return nil;
    }

    if (value.indexOf("/") !== -1 || value.indexOf(".") !== -1)
    {
        var path = /^([a-z]+:|\/)/i.test(value) ? value : [[CPBundle mainBundle] pathForResource:value];
        return [[CPImage alloc] initWithContentsOfFile:path];
    }

    return [CPImage imageNamed:value];
}

@end
