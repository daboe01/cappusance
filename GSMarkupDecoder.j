/* -*-objc-*-
   GSMarkupDecoder.j - turns a .gsmarkup XML document into tag objects

   Author: Daniel Boehringer (2012)

   This library is free software; you can redistribute it and/or
   modify it under the terms of the GNU Library General Public
   License as published by the Free Software Foundation; either
   version 2 of the License, or (at your option) any later version.
*/

/*
 * A .gsmarkup file has up to three sections:
 *
 *   <objects>     windows, views, controllers ...
 *   <entities>    Fireside entities (database schema)
 *   <connectors>  outlets, actions and bindings
 *
 * Every element becomes a tag object.  Attribute values starting with "#"
 * are references to other objects; they are turned into outlet connectors
 * automatically (except for bindings and colours, which are handled
 * elsewhere).
 */

@import <Foundation/Foundation.j>
@import "GSRenaissanceCompat.j"
@import "GSMarkupConnector.j"
@import "GSMarkupTagObjectAdditions.j"

@class GSMarkupArrayController
@class FSEntity

@implementation CPString (CapitalizedString)

- (CPString)stringByUppercasingFirstCharacter
{
    if (![self length])
        return self;

    return self.charAt(0).toUpperCase() + self.substring(1);
}

- (CPString)trimmedString
{
    return self.replace(/^\s+|\s+$/g, "");
}

@end


@implementation CPData (FileLoading)

/* Synchronous; kept for compatibility with existing loading code.  */
- (id)initWithContentsOfURL:(CPURL)aURL
{
    return [CPURLConnection sendSynchronousRequest:[CPURLRequest requestWithURL:aURL] returningResponse:nil];
}

- (id)initWithContentsOfFile:(CPString)aPath
{
    return [self initWithContentsOfURL:[CPURL URLWithString:aPath]];
}

@end


/* Tag names whose class cannot be derived from the name.  */
var GSMarkupTagAliases = {
    "secureField":          "GSMarkupTagSecureTextField",
    "progressIndicator":    "GSMarkupTagProgressIndicator",
    "progresIndicator":     "GSMarkupTagProgressIndicator",
    "comboBoxTagValue":     "GSMarkupTagComboBoxTagValue",
    "buttonBar":            "GSMarkupTagButtonBar",
    "ButtonBar":            "GSMarkupTagButtonBar"
};

var GSMarkupObjectClassFormats    = ["GSMarkup%@Tag", "GSMarkupTag%@", "GS%@Tag", "GSTag%@", "%@Tag", "Tag%@"],
    GSMarkupConnectorClassFormats = ["GSMarkup%@Connector", "GSMarkupConnector%@", "GS%@Connector", "GSConnector%@", "%@Connector", "Connector%@"],
    GSMarkupEntityClassFormats    = ["GSMarkup%@"];

/* Attributes whose "#..." value is NOT an outlet.  */
function GSMarkupAttributeIsReferenceFree(aKey)
{
    return /Binding$/.test(aKey) || /colou?r$/i.test(aKey);
}


@implementation GSMarkupDecoder : CPObject
{
    int                 _uniqueID;
    CPString            _xmlStr;

    CPMutableDictionary _nameTable;
    CPMutableDictionary _replicationNameTable;
    CPDictionary        _externalNameTable;
    CPMutableDictionary _tagNameToObjectClass;

    CPMutableArray      _objects;
    CPMutableArray      _connectors;
    CPMutableArray      _entities;

    /* Given to every decoded tag before any platform object is built.  */
    GSMarkupLocalizer   _localizer  @accessors(property=localizer);
    GSMarkupAwaker      _awaker     @accessors(property=awaker);
}

+ (id)decoderWithContentsOfFile:(CPString)aFile
{
    return [[self alloc] initWithContentsOfFile:aFile];
}

- (id)initWithContentsOfFile:(CPString)aFile
{
    return [self initWithData:[[CPData alloc] initWithContentsOfFile:aFile]];
}

- (id)initWithData:(CPData)someData
{
    return [self initWithXMLString:[someData rawString]];
}

- (id)initWithXMLString:(CPString)anXMLString
{
    self = [super init];

    if (self)
    {
        _uniqueID = 0;
        _xmlStr = anXMLString;
        _nameTable = [CPMutableDictionary dictionary];
        _replicationNameTable = [CPMutableDictionary dictionary];
        _externalNameTable = [CPDictionary dictionary];
        _tagNameToObjectClass = [CPMutableDictionary dictionary];
        _objects = [];
        _connectors = [];
        _entities = [];
    }

    return self;
}

- (void)setExternalNameTable:(CPDictionary)aContext
{
    _externalNameTable = aContext || [CPDictionary dictionary];
}

/*! Makes <tagName> decode as an instance of the tag class named className.  */
- (void)setObjectClass:(CPString)aClassName forTagName:(CPString)aTagName
{
    [_tagNameToObjectClass setObject:aClassName forKey:aTagName];
}

- (CPDictionary)nameTable  { return _nameTable; }
- (CPArray)objects         { return _objects; }
- (CPArray)connectors      { return _connectors; }
- (CPArray)entities        { return _entities; }

#pragma mark - Class lookup

- (Class)objectClassForTagName:(CPString)aTagName mappedByFormatArray:(CPArray)someFormats
{
    var mapped = [_tagNameToObjectClass objectForKey:aTagName] || GSMarkupTagAliases[aTagName];

    if (mapped)
    {
        var mappedClass = CPClassFromString(mapped);

        if (mappedClass)
            return mappedClass;
    }

    var capitalized = [aTagName stringByUppercasingFirstCharacter];

    for (var i = 0; i < someFormats.length; i++)
    {
        var aClass = CPClassFromString(someFormats[i].replace("%@", capitalized));

        if (aClass)
            return aClass;
    }

    return Nil;
}

- (Class)objectClassForTagName:(CPString)aTagName
{
    return [self objectClassForTagName:aTagName mappedByFormatArray:GSMarkupObjectClassFormats];
}

- (Class)connectorClassForTagName:(CPString)aTagName
{
    if (aTagName === @"control")
        return [GSMarkupControlConnector class];

    if (aTagName === @"outlet")
        return [GSMarkupOutletConnector class];

    if (aTagName === @"binding")
        return [GSMarkupBindingConnector class];

    return [self objectClassForTagName:aTagName mappedByFormatArray:GSMarkupConnectorClassFormats];
}

- (Class)entityClassForTagName:(CPString)aTagName
{
    return [self objectClassForTagName:aTagName mappedByFormatArray:GSMarkupEntityClassFormats];
}

- (Class)_classForElementName:(CPString)aName
{
    if (aName.charAt(0) === "#")    // #text, #comment, #cdata-section
        return Nil;

    return [self objectClassForTagName:aName] || [self connectorClassForTagName:aName] || [self entityClassForTagName:aName];
}

#pragma mark - DOM processing

- (CPMutableDictionary)attributesForDOMNode:(id)aDOMNode
{
    var attributes = aDOMNode.attributes;

    if (!attributes)
        return nil;

    var result = [CPMutableDictionary dictionary];

    for (var i = 0; i < attributes.length; i++)
        [result setObject:attributes[i].nodeValue forKey:attributes[i].nodeName];

    return result;
}

/*!
    Returns the decoded child elements, or - if there are none - an array
    with the trimmed text content, or an empty array.
*/
- (CPArray)insertChildrenOfDOMNode:(id)aDOMNode intoContainer:(id)aContainer
{
    if (!aDOMNode || !aDOMNode.childNodes)
        return [];

    var children = aDOMNode.childNodes,
        tagChildren = [],
        text = "";

    for (var i = 0; i < children.length; i++)
    {
        var child = children[i];

        if (child.nodeType === 1)
        {
            var object = [self insertMarkupObjectFromDOMNode:child intoContainer:nil section:aContainer];

            if (object)
                tagChildren.push(object);
        }
        else if (child.nodeType === 3 || child.nodeType === 4)
            text += child.nodeValue;
    }

    if (tagChildren.length)
        return tagChildren;

    text = [text trimmedString];

    return text.length ? [text] : [];
}

- (id)insertMarkupObjectFromDOMNode:(id)aDOMNode intoContainer:(id)aContainer
{
    return [self insertMarkupObjectFromDOMNode:aDOMNode intoContainer:aContainer section:aContainer];
}

/*!
    aContainer receives the new object (nil for nested elements); aSection
    is the top level section (_objects, _entities or _connectors) the
    element belongs to.
*/
- (id)insertMarkupObjectFromDOMNode:(id)aDOMNode intoContainer:(id)aContainer section:(id)aSection
{
    if (aDOMNode.nodeType !== 1)
        return nil;

    var nodeName = aDOMNode.nodeName,
        tagClass = [self _classForElementName:nodeName];

    if (!tagClass)
    {
        CPLog.warn("GSMarkupDecoder: unknown tag <" + nodeName + ">");
        return nil;
    }

    var attributes = [self attributesForDOMNode:aDOMNode],
        objectId = [attributes objectForKey:@"id"] || ("__gs_" + nodeName + (++_uniqueID)),
        isConnector = (aSection === _connectors);

    if (!isConnector)
    {
        var keys = [attributes allKeys];

        for (var i = 0; i < keys.length; i++)
        {
            var key = keys[i],
                value = [attributes objectForKey:key];

            if (!key.length || key === @"id" || GSMarkupAttributeIsReferenceFree(key))
                continue;

            if (!(key === @"delegate" || (value && [value hasPrefix:@"#"])))
                continue;

            if (aSection === _entities)
            {
                /* Entities are built before the connectors run; resolve
                 * references to external objects (e.g. the store) now.  */
                [attributes setObject:[GSMarkupConnector getObjectForIdString:value usingNameTable:_externalNameTable] forKey:key];
            }
            else
            {
                /* Key-value paths after a dot are resolved when the outlet
                 * is established.  */
                [_connectors addObject:[[GSMarkupOutletConnector alloc] initWithSource:objectId target:value label:key]];
                [attributes removeObjectForKey:key];
            }
        }
    }

    var content = [self insertChildrenOfDOMNode:aDOMNode intoContainer:aSection],
        object = [[tagClass alloc] initWithAttributes:attributes content:content];

    if (!object)
        return nil;

    if (aContainer)
        aContainer.push(object);

    if (!isConnector)
        [_nameTable setObject:object forKey:objectId];

    return object;
}

- (void)processDOMNode:(id)aDOMNode intoContainer:(id)aContainer
{
    if (!aDOMNode || !aDOMNode.childNodes)
        return;

    for (var i = 0; i < aDOMNode.childNodes.length; i++)
        [self insertMarkupObjectFromDOMNode:aDOMNode.childNodes[i] intoContainer:aContainer section:aContainer];
}

- (id)parseXMLString:(CPString)anXMLString
{
    if (typeof DOMParser === "undefined")
        [CPException raise:CPInternalInconsistencyException reason:@"GSMarkupDecoder: no XML parser available"];

    var document = (new DOMParser()).parseFromString(anXMLString || "", "text/xml"),
        errors = document.getElementsByTagName("parsererror");

    if (errors.length)
    {
        CPLog.error("GSMarkupDecoder: invalid XML: " + errors[0].textContent);
        return nil;
    }

    return document;
}

#pragma mark - Post processing

/* Replace symbolic relationship targets with the real entities.  */
- (void)_postprocessEntities
{
    for (var i = 0; i < _entities.length; i++)
    {
        var rels = [[_entities[i] platformObject] relationships] || [];

        for (var j = 0; j < rels.length; j++)
        {
            var target = [rels[j] target];

            if ([target isKindOfClass:[CPString class]])
            {
                var entity = [[_nameTable objectForKey:target] platformObject];

                if (!entity)
                    CPLog.warn("GSMarkupDecoder: relationship '" + [rels[j] name] + "' has unknown target entity '" + target + "'");

                [rels[j] setTarget:entity];
            }
        }
    }
}

/*!
    Resolves "name.key.path" against the decoded objects, or "#name.path"
    against the external name table (whose objects are platform objects).
*/
- (id)_getObjectForIdString:(CPString)anIdString
{
    if ([anIdString hasPrefix:@"#"])
        return [GSMarkupConnector getObjectForIdString:anIdString usingNameTable:_externalNameTable];

    return [GSMarkupConnector getPlatformObjectForIdString:anIdString usingNameTable:_nameTable];
}

/* Resolves an entity name, including replicated entities ("name@2").  */
- (FSEntity)_entityNamed:(CPString)aName
{
    var entity = [_replicationNameTable objectForKey:aName] || [[_nameTable objectForKey:aName] platformObject];

    if (entity)
        return entity;

    var match = /^(.+)@([0-9]+)$/.exec(aName);

    if (match)
    {
        var original = [[_nameTable objectForKey:match[1]] platformObject];

        if (original)
        {
            entity = [original copyOfEntity];
            [_replicationNameTable setObject:entity forKey:aName];
        }
    }

    if (!entity)
        CPLog.warn("GSMarkupDecoder: unknown entity '" + aName + "'");

    return entity;
}

- (void)_postprocessForEntities:(CPArray)someTags
{
    for (var i = 0; i < someTags.length; i++)
    {
        var tag = someTags[i];

        if (![tag isKindOfClass:[GSMarkupTagObject class]])
            continue;

        var attributes = [tag attributes],
            sortDescriptor = [attributes objectForKey:@"sortDescriptor"];

        /* sortDescriptor="byName,byDate" on any controller.  */
        if (sortDescriptor && [[tag platformObject] respondsToSelector:@selector(setSortDescriptors:)])
        {
            var descriptors = sortDescriptor.split(",").map(function(aName)
            {
                return [self _getObjectForIdString:[aName trimmedString]];
            }).filter(function(aDescriptor) { return !!aDescriptor; });

            [[tag platformObject] setSortDescriptors:descriptors];
        }

        if ([tag isKindOfClass:[GSMarkupArrayController class]])
        {
            var controller = [tag platformObject],
                entityName = [attributes objectForKey:@"entity"],
                entity = entityName ? [self _entityNamed:entityName] : nil;

            if (entity)
            {
                [controller setEntity:entity];

                if ([tag boolValueForAttribute:@"autoFetch"] === 1)
                    [controller fullyReloadAsyncKeepingCache:YES];
                else if ([tag boolValueForAttribute:@"autoFetchSync"] === 1)
                    [controller setContent:[entity allObjects]];
            }
        }

        [self _postprocessForEntities:[tag content]];
    }
}

- (void)parse
{
    var document = [self parseXMLString:_xmlStr];

    if (!document)
        return;

    [self processDOMNode:document.getElementsByTagName("objects")[0] intoContainer:_objects];
    [self processDOMNode:document.getElementsByTagName("entities")[0] intoContainer:_entities];
    [self processDOMNode:document.getElementsByTagName("connectors")[0] intoContainer:_connectors];

    /* Post-processing builds platform objects: they must already be
     * localized and registered with the awaker.  */
    var tags = _objects.concat(_entities);

    for (var i = 0; i < tags.length; i++)
    {
        if (_localizer)
            [tags[i] setLocalizer:_localizer];

        if (_awaker)
            [tags[i] setAwaker:_awaker];
    }

    [self _postprocessEntities];

    [self _postprocessForEntities:_objects];
    [self _postprocessForBindings:_objects];
}

@end
