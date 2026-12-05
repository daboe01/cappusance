/* -*-objc-*-
   GSMarkupTagMenuItem.j - <menuItem>, <menuSeparator>

   Copyright (C) 2002 Free Software Foundation, Inc.
   Author: Nicola Pero <n.pero@mi.flashnet.it>

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * <menuItem title="Open..." action="open:" keyEquivalent="o"
 *           keyEquivalentModifierMask="commandKey|shiftKey" target="#CPOwner"
 *           image="open.png" tag="1" state="on|off|mixed" enabled="yes"
 *           hidden="no" toolTip="..." indentationLevel="1" alternate="no"
 *           representedObject="any string"/>
 */

@import "GSMarkupTagObjectAdditions.j"
@import "GSMarkupTagButton.j"

@implementation GSMarkupTagMenuItem : GSMarkupTagObject

+ (CPString)tagName
{
    return @"menuItem";
}

+ (CPArray)localizableAttributes
{
    return [@"title", @"toolTip"];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"image",                        GSMarkupImageAttribute,     @selector(setImage:)),
        GSAttr(@"alternateImage",               GSMarkupImageAttribute,     @selector(setAlternateImage:)),
        GSAttr(@"tag",                          GSMarkupIntAttribute,       @selector(setTag:)),
        GSAttr(@"enabled",                      GSMarkupBoolAttribute,      @selector(setEnabled:)),
        GSAttr(@"hidden",                       GSMarkupBoolAttribute,      @selector(setHidden:)),
        GSAttr(@"state",                        GSMarkupEnumAttribute,      @selector(setState:), GSStateValues()),
        GSAttr(@"keyEquivalentModifierMask",    GSMarkupMaskAttribute,      @selector(setKeyEquivalentModifierMask:), GSKeyModifierValues()),
        GSAttr(@"toolTip",                      GSMarkupLocalizedAttribute, @selector(setToolTip:)),
        GSAttr(@"indentationLevel",             GSMarkupIntAttribute,       @selector(setIndentationLevel:)),
        GSAttr(@"alternate",                    GSMarkupBoolAttribute,      @selector(setAlternate:)),
        GSAttr(@"representedObject",            GSMarkupStringAttribute,    @selector(setRepresentedObject:)),
        GSAttr(@"font",                         GSMarkupFontAttribute,      @selector(setFont:)),
        GSAttr(@"textColor",                    GSMarkupColorAttribute,     @selector(setTextColor:))
    ]);
}

- (id)allocPlatformObject
{
    return [CPMenuItem alloc];
}

- (SEL)_action
{
    var action = [_attributes objectForKey:@"action"];
    return action ? CPSelectorFromString(action) : nil;
}

- (CPString)_keyEquivalent
{
    var keyEquivalent = [_attributes objectForKey:@"keyEquivalent"];

    if (keyEquivalent === nil && [_attributes objectForKey:@"key"] !== nil)
    {
        CPLog.warn("The 'key' attribute of <menuItem> is obsolete; use 'keyEquivalent'");
        keyEquivalent = [_attributes objectForKey:@"key"];
    }

    return keyEquivalent || @"";
}

- (id)initPlatformObject:(id)aPlatformObject
{
    return [aPlatformObject initWithTitle:[self localizedStringValueForAttribute:@"title"] || @""
                                   action:[self _action]
                            keyEquivalent:[self _keyEquivalent]];
}

@end


@implementation GSMarkupTagMenuSeparator : GSMarkupTagMenuItem

+ (CPString)tagName
{
    return @"menuSeparator";
}

- (id)allocPlatformObject
{
    return [CPMenuItem separatorItem];
}

- (id)initPlatformObject:(id)aPlatformObject
{
    return aPlatformObject;
}

+ (CPArray)attributeSpecs
{
    return [];
}

@end
