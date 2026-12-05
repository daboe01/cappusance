/* -*-objc-*-
   GSMarkupBundleAdditions.j - loading .gsmarkup files

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

@import <Foundation/Foundation.j>
@import "GSMarkupDecoder.j"
@import "GSMarkupDecoderBindings.j"
@import "GSMarkupAwaker.j"
@import "GSMarkupLocalizer.j"
@import "GSMarkupConnector.j"

GSMarkupBundleDidLoadGSMarkupNotification = @"GSMarkupBundleDidLoadGSMarkupNotification";

var GSMarkupStaticNameTable = nil,
    GSMarkupSharedDecoder = nil;

@implementation CPBundle (GSMarkupBundleStaticObjects)

/*! The decoder of the most recently loaded file.  */
+ (GSMarkupDecoder)sharedGSMarkupDecoder
{
    return GSMarkupSharedDecoder;
}

/*! Objects available to every markup file by name (CPApp is registered automatically).  */
+ (void)registerStaticObject:(id)anObject withName:(CPString)aName
{
    if (!GSMarkupStaticNameTable)
        GSMarkupStaticNameTable = [CPMutableDictionary dictionary];

    [GSMarkupStaticNameTable setObject:anObject forKey:aName];
}

/*!
    Decodes markup data and connects it.

    aContext is the external name table; it usually contains the owner under
    "CPOwner".  If it contains a mutable array under "CPTopLevelObjects" the
    top level objects are appended to it, and a mutable dictionary under
    "GSMarkupNameTable" receives the resulting name table.

    aMapping maps tag names to tag class names.

    Returns the decoder on success, nil otherwise.
*/
+ (id)loadGSMarkupData:(CPData)someData
     externalNameTable:(CPDictionary)aContext
localizableStringsTable:(CPString)aTable
              inBundle:(CPBundle)aBundle
            tagMapping:(CPDictionary)aMapping
{
    if (!someData)
        return nil;

    var application = [CPApplication sharedApplication];

    if (application)
        [self registerStaticObject:application withName:@"CPApp"];

    aBundle = aBundle || [CPBundle mainBundle];
    aContext = aContext || [CPDictionary dictionary];

    var decoder = [[GSMarkupDecoder alloc] initWithXMLString:[someData rawString]];

    GSMarkupSharedDecoder = decoder;

    [decoder setExternalNameTable:aContext];

    /* The mapping must be known before parsing.  */
    if (aMapping)
    {
        var mappedTags = [aMapping allKeys];

        for (var i = 0; i < mappedTags.length; i++)
            [decoder setObjectClass:[aMapping objectForKey:mappedTags[i]] forTagName:mappedTags[i]];
    }

    var awaker = [[GSMarkupAwaker alloc] init],
        localizer = [[GSMarkupLocalizer alloc] initWithTable:aTable bundle:aBundle],
        objects = [decoder objects];

    /* Localizer and awaker must be set before any platform object is built,
     * which happens during the post-processing in -parse.  */
    [decoder setLocalizer:localizer];
    [decoder setAwaker:awaker];
    [decoder parse];

    var platformObjects = [];

    for (var i = 0; i < objects.length; i++)
    {
        var platformObject = [objects[i] platformObject];

        if (platformObject)
            platformObjects.push(platformObject);
    }

    /* Replace tag objects with platform objects in the name table.  */
    var nameTable = [CPMutableDictionary dictionary],
        decodedTable = [decoder nameTable],
        keys = [decodedTable allKeys];

    for (var i = 0; i < keys.length; i++)
    {
        var platformObject = [[decodedTable objectForKey:keys[i]] platformObject];

        if (platformObject)
            [nameTable setObject:platformObject forKey:keys[i]];
    }

    /* External objects; CPTopLevelObjects is special.  */
    var topLevelObjects = nil,
        contextKeys = [aContext allKeys];

    for (var i = 0; i < contextKeys.length; i++)
    {
        var key = contextKeys[i],
            object = [aContext objectForKey:key];

        if (key === @"CPTopLevelObjects" && [object isKindOfClass:[CPArray class]])
            topLevelObjects = object;
        else
            [nameTable setObject:object forKey:key];
    }

    if (GSMarkupStaticNameTable)
        [nameTable addEntriesFromDictionary:GSMarkupStaticNameTable];

    var connectors = [decoder connectors];

    for (var i = 0; i < connectors.length; i++)
        [connectors[i] establishConnectionUsingNameTable:nameTable];

    var owner = [nameTable objectForKey:@"CPOwner"];

    if (owner)
        [awaker registerObject:owner];

    [awaker awakeObjects];

    var notification = [CPNotification notificationWithName:GSMarkupBundleDidLoadGSMarkupNotification
                                                     object:owner
                                                   userInfo:@{ @"CPTopLevelObjects": platformObjects.slice() }];

    if (owner && [owner respondsToSelector:@selector(bundleDidLoadGSMarkup:)])
        [owner bundleDidLoadGSMarkup:notification];

    [[CPNotificationCenter defaultCenter] postNotification:notification];

    if (topLevelObjects)
        [topLevelObjects addObjectsFromArray:platformObjects];

    var outputTable = [aContext objectForKey:@"GSMarkupNameTable"];

    if (outputTable && [outputTable isKindOfClass:[CPDictionary class]])
    {
        [outputTable removeAllObjects];

        var outputKeys = [nameTable allKeys];

        for (var i = 0; i < outputKeys.length; i++)
            if ([aContext objectForKey:outputKeys[i]] === nil)
                [outputTable setObject:[nameTable objectForKey:outputKeys[i]] forKey:outputKeys[i]];
    }

    return decoder;
}

+ (CPDictionary)_contextForOwner:(id)anOwner
{
    return anOwner ? @{ @"CPOwner": anOwner } : @{};
}

+ (CPURL)_URLForResourceNamed:(CPString)aFileName inBundle:(CPBundle)aBundle
{
    if (/^([a-z]+:|\/)/i.test(aFileName))
        return [CPURL URLWithString:aFileName];

    return [CPURL URLWithString:[(aBundle || [CPBundle mainBundle]) resourcePath] + "/" + aFileName];
}

/*! Synchronously loads a resource file of the main bundle.  */
+ (id)loadResourceNamed:(CPString)aFileName owner:(id)anOwner
{
    var data = [[CPData alloc] initWithContentsOfURL:[self _URLForResourceNamed:aFileName inBundle:nil]];

    if (!data)
    {
        CPLog.error("CPBundle: cannot load markup file '" + aFileName + "'");
        return nil;
    }

    return [CPBundle loadGSMarkupData:data
                    externalNameTable:[self _contextForOwner:anOwner]
              localizableStringsTable:nil
                             inBundle:nil
                           tagMapping:nil];
}

/*! Historical spelling, kept for compatibility.  */
+ (id)loadRessourceNamed:(CPString)aFileName owner:(id)anOwner
{
    return [self loadResourceNamed:aFileName owner:anOwner];
}

/*! GNUstep Renaissance API: loads "<name>.gsmarkup".  */
+ (BOOL)loadGSMarkupNamed:(CPString)aName owner:(id)anOwner
{
    var fileName = [aName hasSuffix:@".gsmarkup"] ? aName : aName + @".gsmarkup";
    return !![self loadResourceNamed:fileName owner:anOwner];
}

/*!
    Asynchronously loads a resource file and calls aHandler(decoder) when
    done (decoder is nil on failure).
*/
+ (void)loadResourceNamed:(CPString)aFileName owner:(id)anOwner completionHandler:(Function)aHandler
{
    [CPURLConnection sendAsynchronousRequest:[CPURLRequest requestWithURL:[self _URLForResourceNamed:aFileName inBundle:nil]]
                                       queue:[CPOperationQueue mainQueue]
                           completionHandler:function(aResponse, someData, anError)
    {
        var decoder = nil;

        if (anError || !someData)
            CPLog.error("CPBundle: cannot load markup file '" + aFileName + "': " + anError);
        else
            decoder = [CPBundle loadGSMarkupData:someData
                               externalNameTable:[CPBundle _contextForOwner:anOwner]
                         localizableStringsTable:nil
                                        inBundle:nil
                                      tagMapping:nil];

        if (aHandler)
            aHandler(decoder);
    }];
}

@end

