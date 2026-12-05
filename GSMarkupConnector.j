/* -*-objc-*-
   GSMarkupConnector.j - <outlet>, <control> and <binding> connectors

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

@import <Foundation/Foundation.j>
@import "GSRenaissanceCompat.j"

@implementation GSMarkupConnector : CPObject

+ (CPString)tagName
{
    return nil;
}

- (id)initWithAttributes:(CPDictionary)someAttributes content:(CPArray)someContent
{
    return [super init];
}

- (CPDictionary)attributes
{
    return @{};
}

- (CPArray)content
{
    return nil;
}

/* Subclass responsibility.  */
- (void)establishConnectionUsingNameTable:(CPDictionary)aNameTable
{
}

/*!
    Resolves "name" or "name.key.path" against the name table.
*/
+ (id)getObjectForIdString:(CPString)anIdString usingNameTable:(CPDictionary)aNameTable
{
    if (!anIdString)
        return nil;

    if ([anIdString hasPrefix:@"#"])
        anIdString = [anIdString substringFromIndex:1];

    var parts = GSSplitObjectPath(anIdString),
        object = [aNameTable objectForKey:parts[0]];

    return parts[1] ? [object valueForKeyPath:parts[1]] : object;
}

/*!
    Like +getObjectForIdString:usingNameTable:, for name tables that contain
    tag objects rather than platform objects.
*/
+ (id)getPlatformObjectForIdString:(CPString)anIdString usingNameTable:(CPDictionary)aNameTable
{
    if (!anIdString)
        return nil;

    if ([anIdString hasPrefix:@"#"])
        anIdString = [anIdString substringFromIndex:1];

    var parts = GSSplitObjectPath(anIdString),
        object = [[aNameTable objectForKey:parts[0]] platformObject];

    return parts[1] ? [object valueForKeyPath:parts[1]] : object;
}

@end


function GSStripHash(aString)
{
    return (aString && [aString hasPrefix:@"#"]) ? [aString substringFromIndex:1] : aString;
}

@implementation GSMarkupOneToOneConnector : GSMarkupConnector
{
    CPString    _source @accessors(property=source);
    CPString    _target @accessors(property=target);
    CPString    _label  @accessors(property=label);
}

- (id)initWithSource:(CPString)aSource target:(CPString)aTarget label:(CPString)aLabel
{
    self = [super init];

    if (self)
    {
        _source = GSStripHash(aSource);
        _target = GSStripHash(aTarget);
        _label = aLabel;
    }

    return self;
}

- (id)initWithAttributes:(CPDictionary)someAttributes content:(CPArray)someContent
{
    return [self initWithSource:[someAttributes objectForKey:@"source"]
                         target:[someAttributes objectForKey:@"target"]
                          label:[someAttributes objectForKey:@"label"]];
}

- (CPString)_labelAttributeName
{
    return @"label";
}

- (CPDictionary)attributes
{
    var attributes = [CPMutableDictionary dictionary];

    [attributes setObject:"#" + _source forKey:@"source"];
    [attributes setObject:"#" + _target forKey:@"target"];

    if (_label)
        [attributes setObject:_label forKey:[self _labelAttributeName]];

    return attributes;
}

- (id)_resolvedSourceUsingNameTable:(CPDictionary)aNameTable
{
    return [GSMarkupConnector getObjectForIdString:_source usingNameTable:aNameTable];
}

- (id)_resolvedTargetUsingNameTable:(CPDictionary)aNameTable
{
    return [GSMarkupConnector getObjectForIdString:_target usingNameTable:aNameTable];
}

- (CPString)description
{
    return [CPString stringWithFormat:@"<%@ source=\"%@\" target=\"%@\" label=\"%@\">",
            CPStringFromClass([self class]), _source, _target, _label];
}

@end


/* <control source="#button" target="#controller" action="doIt:"/>  */
@implementation GSMarkupControlConnector : GSMarkupOneToOneConnector

+ (CPString)tagName
{
    return @"control";
}

- (id)initWithAttributes:(CPDictionary)someAttributes content:(CPArray)someContent
{
    return [self initWithSource:[someAttributes objectForKey:@"source"]
                         target:[someAttributes objectForKey:@"target"]
                          label:[someAttributes objectForKey:@"action"] || [someAttributes objectForKey:@"label"]];
}

- (CPString)_labelAttributeName
{
    return @"action";
}

- (void)establishConnectionUsingNameTable:(CPDictionary)aNameTable
{
    var source = [self _resolvedSourceUsingNameTable:aNameTable],
        target = [self _resolvedTargetUsingNameTable:aNameTable];

    if (!source)
    {
        CPLog.warn("<control>: unknown source '" + _source + "'");
        return;
    }

    if (_label)
        [source setAction:CPSelectorFromString(_label)];

    [source setTarget:target];
}

@end


/* <outlet source="#CPOwner" target="#window" key="mainWindow"/>  */
@implementation GSMarkupOutletConnector : GSMarkupOneToOneConnector

+ (CPString)tagName
{
    return @"outlet";
}

- (id)initWithAttributes:(CPDictionary)someAttributes content:(CPArray)someContent
{
    return [self initWithSource:[someAttributes objectForKey:@"source"]
                         target:[someAttributes objectForKey:@"target"]
                          label:[someAttributes objectForKey:@"key"] || [someAttributes objectForKey:@"label"]];
}

- (CPString)_labelAttributeName
{
    return @"key";
}

- (void)establishConnectionUsingNameTable:(CPDictionary)aNameTable
{
    var key = GSStripHash(_label);

    if (!key)
    {
        CPLog.warn("<outlet>: missing key for source '" + _source + "'");
        return;
    }

    var source = [self _resolvedSourceUsingNameTable:aNameTable],
        target = [self _resolvedTargetUsingNameTable:aNameTable];

    if (!source)
    {
        CPLog.warn("<outlet>: unknown source '" + _source + "' for key '" + key + "'");
        return;
    }

    [source setValue:target forKey:key];
}

@end


/*
 * <binding source="#field" target="#controller" label="selection.name"
 *          binding="value" continuous="YES" nullPlaceholder="-"/>
 *
 * "binding" defaults to "value"; "label" (or "keyPath") is the key path on
 * the target.
 */
@implementation GSMarkupBindingConnector : GSMarkupOneToOneConnector
{
    CPString        _entityName;
    CPString        _bindingName;
    CPDictionary    _options;
}

+ (CPString)tagName
{
    return @"binding";
}

- (id)initWithAttributes:(CPDictionary)someAttributes content:(CPArray)someContent
{
    self = [self initWithSource:[someAttributes objectForKey:@"source"]
                         target:[someAttributes objectForKey:@"target"]
                          label:[someAttributes objectForKey:@"keyPath"] || [someAttributes objectForKey:@"label"]];

    if (self)
    {
        _entityName = [someAttributes objectForKey:@"entity"];
        _bindingName = [someAttributes objectForKey:@"binding"] || CPValueBinding;

        var options = [CPMutableDictionary dictionary],
            continuous = [someAttributes objectForKey:@"continuous"],
            placeholder = [someAttributes objectForKey:@"nullPlaceholder"],
            transformer = [someAttributes objectForKey:@"valueTransformer"];

        if (continuous && /^(y|yes|true|1)$/i.test(continuous))
            [options setObject:YES forKey:CPContinuouslyUpdatesValueBindingOption];

        if (placeholder !== nil)
            [options setObject:placeholder forKey:CPNullPlaceholderBindingOption];

        if (transformer)
            [options setObject:transformer forKey:CPValueTransformerNameBindingOption];

        _options = [options count] ? options : nil;
    }

    return self;
}

- (void)establishConnectionUsingNameTable:(CPDictionary)aNameTable
{
    var source = [self _resolvedSourceUsingNameTable:aNameTable],
        target = [self _resolvedTargetUsingNameTable:aNameTable];

    if (!source || !target || !_label)
    {
        CPLog.warn("<binding>: cannot bind " + _source + " to " + _target + "." + _label);
        return;
    }

    [source bind:_bindingName toObject:target withKeyPath:_label options:_options];
}

@end
