/*
 * Fireside.j
 *
 * Fireside: yet another restful ORM mapper for cappuccino
 * (C) 2017-2025 by Daniel Böhringer
 * Live-Sync Edition
 *
 * REST conventions (relative to the store's base URL):
 *
 *   GET    /<table>                       all rows
 *   GET    /<table>/<column>/<value>      rows where column = value
 *   GET    /<table>/<column>/like/<value> fuzzy match
 *   POST   /<table>/<pk>                  insert, answers {"pk": <new id>}
 *   PATCH  /<table>/<pk>/<id>             update
 *   DELETE /<table>/<pk>/<id>             delete
 *   WS     /socket                        push notifications
 *                                         {table, pk, type, data, truncated}
 */

@import <Foundation/Foundation.j>
@import "FSMutableArray.j"

@class FSStore
@class FSObject
@class FSRelationship

#pragma mark - Constants

@typedef FSRelationshipType
FSRelationshipTypeToOne  = 0;
FSRelationshipTypeToMany = 1;
FSRelationshipTypeFuzzy  = 2;

/* userInfo: type, table, pk, object  */
FSStoreDidApplyRemoteChangeNotification = @"FSStoreDidApplyRemoteChangeNotification";
/* userInfo: payload (the raw JSON object, e.g. for TASK_PROGRESS messages)  */
FSStoreDidReceivePushNotification       = @"FSStoreDidReceivePushNotification";
/* userInfo: type, object, error, statusCode  */
FSStoreRequestDidFailNotification       = @"FSStoreRequestDidFailNotification";


#pragma mark - Utilities

@implementation CPNull (FSFix)
- (CPString)stringValue { return "NULL"; }
@end

@implementation CPArray (AllObjects)
- (CPArray)allObjects { return self; }
@end

@implementation CPString (DataFix)
- (CPString)rawString { return self; }
@end

@implementation CPDictionary (JSONExport)

- (CPString)toJSON
{
    var keys = [self allKeys],
        o = {},
        nullObject = [CPNull null];

    for (var i = 0; i < keys.length; i++)
    {
        var value = [self objectForKey:keys[i]];
        o[keys[i]] = (value === nullObject) ? null : value;
    }

    return JSON.stringify(o);
}

@end

/* Loose equality for values coming from JSON or from the UI.  */
function FSValuesEqual(a, b)
{
    if (a === b)
        return YES;

    if (a === nil || a === undefined || b === nil || b === undefined)
        return NO;

    if (typeof a === "object" || typeof b === "object")
    {
        if (a.isa && b.isa)
            return [a isEqual:b];

        try { return JSON.stringify(a) === JSON.stringify(b); }
        catch (e) { return NO; }
    }

    return String(a) === String(b);
}

function FSIsEmptyKey(aKey)
{
    return aKey === nil || aKey === undefined || aKey === "" || aKey === [CPNull null];
}


#pragma mark - FSEntity

@implementation FSEntity : CPObject
{
    CPString            _name       @accessors(property=name);
    CPString            _pk         @accessors(property=pk);
    CPSet               _columns    @accessors(property=columns);
    FSStore             _store      @accessors(property=store);
    id                  _delegate   @accessors(property=delegate);

    CPMutableSet        _relations;
    CPMutableSet        _numerics;
    CPMutableSet        _optimistics;
    CPMutableDictionary _formatters;

    /* pk -> FSObject.  Keeps exactly one object per row ("singletons"), which
     * array controllers rely on to preserve their selection.  */
    Object              _pkcache;

    /* Live sync bookkeeping.  */
    Array               _liveArrays;
    Array               _controllers;
}

- (id)initWithName:(CPString)aName andStore:(FSStore)aStore
{
    self = [super init];

    if (self)
    {
        _name = aName;
        _store = aStore;
        _relations = [CPMutableSet set];
        _numerics = [CPMutableSet set];
        _optimistics = [CPMutableSet set];
        _pkcache = {};
        _liveArrays = [];
        _controllers = [];

        /* Register right away so that push notifications for this table are
         * applied even before the first fetch.  */
        if (_store && _name && [_store respondsToSelector:@selector(registerEntity:)])
            [_store registerEntity:self];
    }

    return self;
}

- (id)init
{
    return [self initWithName:nil andStore:nil];
}

- (void)setStore:(FSStore)aStore
{
    _store = aStore;

    if (_store && _name && [_store respondsToSelector:@selector(registerEntity:)])
        [_store registerEntity:self];
}

/*! A second entity sharing the cache and schema, but with its own live arrays and controllers.  */
- (FSEntity)copyOfEntity
{
    var other = [[FSEntity alloc] init];

    other._name = _name;
    other._pk = _pk;
    other._columns = _columns;
    other._relations = _relations;
    other._numerics = _numerics;
    other._optimistics = _optimistics;
    other._store = _store;
    other._delegate = _delegate;
    other._pkcache = _pkcache;
    other._formatters = _formatters;

    return other;
}

#pragma mark Relationships

- (FSRelationship)relationshipWithTarget:(CPString)targetEntityName
{
    var rels = [_relations allObjects];

    for (var i = 0; i < rels.length; i++)
    {
        var target = [rels[i] target];

        if (target && [target respondsToSelector:@selector(name)] && [[target name] isEqualToString:targetEntityName])
            return rels[i];
    }

    return nil;
}

- (FSRelationship)relationshipWithName:(CPString)aName
{
    var rels = [_relations allObjects];

    for (var i = 0; i < rels.length; i++)
        if ([rels[i] name] == aName)
            return rels[i];

    return nil;
}

- (void)addRelationship:(FSRelationship)aRelationship
{
    [_relations addObject:aRelationship];
}

- (void)setRelationship:(FSRelationship)aRelationship forTarget:(CPString)aTarget
{
    var existing = [self relationshipWithTarget:aTarget];

    if (existing)
        [_relations removeObject:existing];

    [_relations addObject:aRelationship];
}

- (CPArray)relationshipsWithTargetProperty:(CPString)aKey
{
    var rels = [_relations allObjects],
        result = [];

    for (var i = 0; i < rels.length; i++)
        if ([rels[i] targetColumn] === aKey)
            result.push(rels[i]);

    return result;
}

- (CPArray)relationshipsWithSourceProperty:(CPString)aKey
{
    var rels = [_relations allObjects],
        result = [];

    for (var i = 0; i < rels.length; i++)
        if ([rels[i] bindingColumn] === aKey)
            result.push(rels[i]);

    return result;
}

- (CPArray)relationships
{
    return [_relations allObjects];
}

- (FSMutableArray)_arrayForArray:(CPArray)someResults withDefaults:(CPDictionary)someDefaults
{
    var array = [[FSMutableArray alloc] initWithArray:someResults ofEntity:self];
    [array setDefaults:someDefaults];
    return array;
}

#pragma mark Columns & formatting

- (void)addNumericColumn:(CPString)aColumn      { [_numerics addObject:aColumn]; }
- (BOOL)isNumericColumn:(CPString)aColumn       { return [_numerics containsObject:aColumn]; }
- (void)addOptimisticColumn:(CPString)aColumn   { [_optimistics addObject:aColumn]; }
- (BOOL)isOptimisticColumn:(CPString)aColumn    { return [_optimistics containsObject:aColumn]; }

- (BOOL)isColumn:(CPString)aKey
{
    return !!_columns && [_columns containsObject:aKey];
}

- (void)setFormatter:(CPFormatter)aFormatter forColumnName:(CPString)aName
{
    if (!_formatters)
        _formatters = [CPMutableDictionary dictionary];

    [_formatters setObject:aFormatter forKey:aName];
}

- (CPFormatter)formatterForColumnName:(CPString)aName
{
    return [_formatters objectForKey:aName];
}

#pragma mark Objects

- (id)createObject
{
    return [self createObjectWithDictionary:nil];
}

- (id)createObjectWithDictionary:(CPDictionary)aDictionary
{
    var object = [[FSObject alloc] initWithEntity:self];

    if (aDictionary)
    {
        object._changes = [CPMutableDictionary dictionary];

        var keys = [aDictionary allKeys];

        for (var i = 0; i < keys.length; i++)
        {
            var key = keys[i],
                value = [aDictionary objectForKey:key],
                formatter = [self formatterForColumnName:key];

            [object._changes setObject:(formatter ? [formatter stringForObjectValue:value] : value) forKey:key];
        }
    }

    return object;
}

- (FSObject)insertObject:(id)anObject
{
    if ([anObject isKindOfClass:[CPDictionary class]])
        anObject = [self createObjectWithDictionary:anObject];

    [_store insertObject:anObject];

    return anObject;
}

- (void)deleteObject:(id)anObject
{
    [_store deleteObject:anObject];
}

- (id)objectWithPK:(id)aPK
{
    var options = [CPDictionary dictionaryWithObject:"1" forKey:"FSSynchronous"],
        result = [_store fetchObjectsWithKey:_pk equallingValue:aPK inEntity:self options:options];

    return [result count] === 1 ? [result objectAtIndex:0] : nil;
}

- (CPArray)allObjects
{
    return [_store fetchAllObjectsInEntity:self];
}

#pragma mark PK cache

- (void)_registerObjectInPKCache:(id)anObject
{
    if (!_pkcache)
        _pkcache = {};

    if (!_pk)
        return;

    var key = [anObject._data objectForKey:_pk];

    if (!FSIsEmptyKey(key))
        _pkcache[key] = anObject;
}

- (void)_unregisterObjectForPK:(id)aPK
{
    if (_pkcache && !FSIsEmptyKey(aPK))
        delete _pkcache[aPK];
}

- (id)_registeredObjectForPK:(id)aPK
{
    if (!_pkcache || FSIsEmptyKey(aPK))
        return nil;

    return _pkcache.hasOwnProperty(aPK) ? _pkcache[aPK] : nil;
}

/*!
    Drops all cached objects.  The next fetch creates fresh objects, which
    means array controllers lose their selection.  Prefer -[FSObject reload].
*/
- (void)_invalidatePKCache
{
    _pkcache = {};
}

#pragma mark Live sync

/*
 * Tracks an array that should receive pushed INSERTs/DELETEs.  Uses WeakRef
 * where available so that FSEntity (which lives forever) does not keep
 * every fetched array alive.
 */
- (void)_registerLiveArray:(CPArray)anArray withMatcher:(Function)aMatcher
{
    if (!_liveArrays)
        _liveArrays = [];

    for (var i = 0; i < _liveArrays.length; i++)
        if (_liveArrays[i].ref.deref() === anArray)
            return;

    var ref = (typeof WeakRef !== "undefined") ? new WeakRef(anArray) : { deref: function() { return anArray; } };

    _liveArrays.push({ ref: ref, matcher: aMatcher });
}

/*
 * Applies a pushed change to all live arrays WITHOUT touching the database
 * (the server already knows about it) and returns the arrays that changed.
 * Never use addObject:/removeObject: here: on FSMutableArrays they would
 * trigger another INSERT/DELETE.
 */
- (CPArray)_applyRemoteChange:(CPString)aType object:(id)anObject
{
    var touched = [];

    if (!_liveArrays || _liveArrays.length === 0)
        return touched;

    var alive = [];

    for (var i = 0; i < _liveArrays.length; i++)
    {
        var entry = _liveArrays[i],
            array = entry.ref.deref();

        if (!array)
            continue;

        alive.push(entry);

        try
        {
            var index = [array indexOfObjectIdenticalTo:anObject];

            if (aType === "INSERT")
            {
                if (index === CPNotFound && entry.matcher && entry.matcher(anObject))
                {
                    if ([array respondsToSelector:@selector(_insertRemoteObject:)])
                        [array _insertRemoteObject:anObject];
                    else
                        array.push(anObject);

                    touched.push(array);
                }
            }
            else if (aType === "DELETE" && index !== CPNotFound)
            {
                if ([array respondsToSelector:@selector(_removeRemoteObject:)])
                    [array _removeRemoteObject:anObject];
                else
                    array.splice(index, 1);

                touched.push(array);
            }
        }
        catch (e)
        {
            CPLog.error("FSEntity: error applying remote change: " + e);
        }
    }

    _liveArrays = alive;

    return touched;
}

- (void)_registerController:(id)aController
{
    if (!_controllers)
        _controllers = [];

    if (_controllers.indexOf(aController) === -1)
        _controllers.push(aController);
}

/*
 * Rearranges the array controllers whose content is one of the changed
 * arrays or contains the changed object.  -rearrangeObjects keeps the
 * selection by identity, which works because objects stay singletons.
 */
- (void)_rearrangeControllersForArrays:(CPArray)someArrays object:(id)anObject
{
    if (!_controllers)
        return;

    for (var i = 0; i < _controllers.length; i++)
    {
        var controller = _controllers[i];

        try
        {
            var content = [controller content];

            if (!content || !content.isa)
                continue;

            var hit = (someArrays && someArrays.indexOf(content) !== -1) ||
                      (anObject && [content indexOfObjectIdenticalTo:anObject] !== CPNotFound);

            if (!hit)
                continue;

            [controller rearrangeObjects];

            /* Make fields bound to selection.xyz re-read their values; the
             * selection itself is unchanged.  */
            if (anObject && [[controller selectedObjects] indexOfObjectIdenticalTo:anObject] !== CPNotFound)
            {
                if ([controller respondsToSelector:@selector(_selectionWillChange)] && [controller respondsToSelector:@selector(_selectionDidChange)])
                {
                    [controller _selectionWillChange];
                    [controller _selectionDidChange];
                }
                else
                {
                    [controller willChangeValueForKey:@"selection"];
                    [controller didChangeValueForKey:@"selection"];
                }
            }
        }
        catch (e)
        {
            CPLog.error("FSEntity: error rearranging controller: " + e);
        }
    }
}

@end


#pragma mark - FSRelationship

var FSAllRelationships = [];

@implementation FSRelationship : CPObject
{
    CPString            _name           @accessors(property=name);
    FSEntity            _source         @accessors(property=source);
    FSEntity            _target         @accessors(property=target);
    CPString            _bindingColumn  @accessors(property=bindingColumn);
    CPString            _targetColumn   @accessors(setter=setTargetColumn:);
    FSRelationshipType  _type           @accessors(property=type);
    BOOL                _runSynced      @accessors(property=runSynced);

    Object              _targetCache;
}

- (id)initWithName:(CPString)aName source:(FSEntity)aSource andTargetEntity:(FSEntity)anEntity
{
    self = [super init];

    if (self)
    {
        _name = aName;
        _source = aSource;
        _target = anEntity;
        _type = FSRelationshipTypeToOne;
        _targetCache = {};

        FSAllRelationships.push(self);
    }

    return self;
}

- (CPString)targetColumn
{
    if (_targetColumn && [_targetColumn length])
        return _targetColumn;

    return [_target pk];
}

- (BOOL)isToMany
{
    return _type == FSRelationshipTypeToMany || _type == FSRelationshipTypeFuzzy;
}

- (CPArray)fetchObjectsForKey:(id)aKey options:(CPDictionary)someOptions
{
    if (FSIsEmptyKey(aKey))
        return nil;

    if (!_targetCache)
        _targetCache = {};

    if (_targetCache.hasOwnProperty(aKey))
        return _targetCache[aKey];

    var result = [[_target store] fetchObjectsWithKey:[self targetColumn] equallingValue:aKey inEntity:_target options:someOptions];

    _targetCache[aKey] = result;

    return result;
}

- (CPArray)fetchObjectsForKey:(id)aKey
{
    return [self fetchObjectsForKey:aKey options:[CPDictionary dictionaryWithObject:"0" forKey:"FSSynchronous"]];
}

/* Only drops this relationship's cache; target objects stay singletons and
 * fresh data is merged into them on the next fetch.  */
- (void)_invalidateCache
{
    _targetCache = {};
}

- (void)_dropCacheForKey:(id)aKey
{
    if (_targetCache && !FSIsEmptyKey(aKey))
        delete _targetCache[aKey];
}

/*
 * Reloads an already cached to-many array in the background and swaps its
 * content once the data has arrived: no empty intermediate state, no
 * flicker, no new object instances.
 */
- (void)_refetchCachedArrayForKey:(id)aKey
{
    var cached = (_targetCache && !FSIsEmptyKey(aKey)) ? _targetCache[aKey] : nil;

    if (!cached || ![cached respondsToSelector:@selector(_setRemoteContent:)])
        return;

    var target = _target,
        store = [target store],
        url = [store _URLStringForEntity:target key:[self targetColumn] value:aKey fuzzy:(_type == FSRelationshipTypeFuzzy)];

    [CPURLConnection sendAsynchronousRequest:[CPURLRequest requestWithURL:url]
                                       queue:[CPOperationQueue mainQueue]
                           completionHandler:function(aResponse, aData, anError)
    {
        if (anError || !aData)
            return;

        try
        {
            var json = JSON.parse([aData rawString]),
                objects = [];

            for (var i = 0; i < json.length; i++)
                objects.push([store _processJSON:json[i] forEntity:target]);

            [cached _setRemoteContent:objects];
            [target _rearrangeControllersForArrays:[cached] object:nil];
        }
        catch (e)
        {
            CPLog.error("FSRelationship: refetch error: " + e);
        }
    }];
}

+ (CPArray)relationshipsWithTargetEntity:(FSEntity)anEntity
{
    var result = [];

    for (var i = 0; i < FSAllRelationships.length; i++)
        if ([FSAllRelationships[i] target] === anEntity)
            result.push(FSAllRelationships[i]);

    return result;
}

@end


#pragma mark - FSStore

@implementation FSStore : CPObject
{
    CPString            _baseURL            @accessors(property=baseURL);
    BOOL                _liveSyncEnabled    @accessors(readonly, getter=isLiveSyncEnabled);

    CPOperationQueue    _persistenceQueue;
    id                  _webSocket;
    int                 _reconnectDelay;
    CPMutableDictionary _registeredEntities;
}

- (id)initWithBaseURL:(CPString)aURL
{
    return [self initWithBaseURL:aURL liveSync:YES];
}

- (id)initWithBaseURL:(CPString)aURL liveSync:(BOOL)shouldSync
{
    self = [super init];

    if (self)
    {
        _baseURL = aURL;
        _registeredEntities = [CPMutableDictionary dictionary];
        _persistenceQueue = [[CPOperationQueue alloc] init];

        /* Writes must reach the server in the order they were made.  */
        if ([_persistenceQueue respondsToSelector:@selector(setMaxConcurrentOperationCount:)])
            [_persistenceQueue setMaxConcurrentOperationCount:1];

        _reconnectDelay = 1000;
        [self setLiveSyncEnabled:shouldSync];
    }

    return self;
}

- (void)registerEntity:(FSEntity)anEntity
{
    var name = [anEntity name];

    /* The first registered entity for a table wins; copies made with
     * -copyOfEntity share its PK cache anyway.  */
    if (name && ![_registeredEntities objectForKey:name])
        [_registeredEntities setObject:anEntity forKey:name];
}

- (FSEntity)entityNamed:(CPString)aName
{
    return [_registeredEntities objectForKey:aName];
}

#pragma mark URLs

- (CPString)_URLStringForEntity:(FSEntity)anEntity key:(CPString)aKey value:(id)aValue fuzzy:(BOOL)isFuzzy
{
    return _baseURL + "/" + [anEntity name] + "/" + aKey + (isFuzzy ? "/like/" : "/") + encodeURIComponent(aValue);
}

- (CPURLRequest)requestForAddressingAllObjectsInEntity:(FSEntity)anEntity
{
    [self registerEntity:anEntity];
    return [CPURLRequest requestWithURL:_baseURL + "/" + [anEntity name]];
}

- (CPURLRequest)requestForInsertingObjectInEntity:(FSEntity)anEntity
{
    [self registerEntity:anEntity];

    var request = [CPURLRequest requestWithURL:_baseURL + "/" + [anEntity name] + "/" + [anEntity pk]];
    [request setHTTPMethod:"POST"];
    [request setValue:"application/json" forHTTPHeaderField:"Content-Type"];

    return request;
}

- (CPURLRequest)_requestForObject:(FSObject)anObject method:(CPString)aMethod
{
    var entity = [anObject entity];

    [self registerEntity:entity];

    var request = [CPURLRequest requestWithURL:[self _URLStringForEntity:entity key:[entity pk] value:[anObject _primaryKeyValue] fuzzy:NO]];
    [request setHTTPMethod:aMethod];
    [request setValue:"application/json" forHTTPHeaderField:"Content-Type"];

    return request;
}

- (CPURLRequest)requestForUpdatingObject:(FSObject)anObject
{
    return [self _requestForObject:anObject method:"PATCH"];
}

- (CPURLRequest)requestForDeletingObject:(FSObject)anObject
{
    return [self _requestForObject:anObject method:"DELETE"];
}

#pragma mark Live sync

- (void)setLiveSyncEnabled:(BOOL)shouldSync
{
    shouldSync = !!shouldSync;

    if (shouldSync === _liveSyncEnabled)
        return;

    _liveSyncEnabled = shouldSync;

    if (_liveSyncEnabled)
        [self _connectWebSocket];
    else if (_webSocket)
    {
        _webSocket.onclose = nil;
        _webSocket.close();
        _webSocket = nil;
    }
}

- (CPString)_webSocketURL
{
    var url = _baseURL;

    /* Resolve relative base URLs against the page location.  */
    if (!/^[a-z]+:\/\//i.test(url) && typeof window !== "undefined" && window.location)
    {
        var location = window.location;

        if (url.charAt(0) === "/")
            url = location.protocol + "//" + location.host + url;
        else
            url = location.href.replace(/[^\/]*$/, "") + url;
    }

    url = url.replace(/^http/i, "ws") + "/socket";

    if (typeof window !== "undefined" && window.G_SESSION)
        url += "?session=" + encodeURIComponent(window.G_SESSION);

    return url;
}

- (void)_connectWebSocket
{
    if (!_liveSyncEnabled || typeof WebSocket === "undefined" || !_baseURL)
        return;

    try
    {
        _webSocket = new WebSocket([self _webSocketURL]);
    }
    catch (e)
    {
        CPLog.error("FSStore: cannot open WebSocket: " + e);
        return;
    }

    _webSocket.onopen = function()
    {
        self._reconnectDelay = 1000;
    };

    _webSocket.onmessage = function(anEvent)
    {
        [self _handlePushNotification:anEvent.data];
    };

    _webSocket.onclose = function()
    {
        if (!self._liveSyncEnabled)
            return;

        /* Exponential back-off, capped at 30 seconds.  */
        window.setTimeout(function() { [self _connectWebSocket]; }, self._reconnectDelay);
        self._reconnectDelay = Math.min(self._reconnectDelay * 2, 30000);
    };
}

- (void)_handlePushNotification:(CPString)aJSONString
{
    var payload;

    try
    {
        payload = JSON.parse(aJSONString);
    }
    catch (e)
    {
        CPLog.error("FSStore: invalid push notification: " + e);
        return;
    }

    [[CPNotificationCenter defaultCenter] postNotificationName:FSStoreDidReceivePushNotification
                                                        object:self
                                                      userInfo:[CPDictionary dictionaryWithObject:payload forKey:@"payload"]];

    if (payload && payload.table)
        [self _applyPushPayload:payload attempt:0];
}

- (void)_applyPushPayload:(Object)aPayload attempt:(int)anAttempt
{
    try
    {
        var entity = [_registeredEntities objectForKey:aPayload.table];

        if (!entity)
            return;

        var object = [entity _registeredObjectForPK:aPayload.pk],
            touched;

        /* 1. DELETE  */
        if (aPayload.type === "DELETE")
        {
            if (!object)
                return;

            touched = [entity _applyRemoteChange:"DELETE" object:object];
            [entity _unregisterObjectForPK:aPayload.pk];
            [entity _rearrangeControllersForArrays:touched object:nil];
            [self _postRemoteChange:"DELETE" entity:entity object:object pk:aPayload.pk];
            return;
        }

        /* 2. Our own INSERT may still be in flight: wait for its answer,
         *    otherwise a second object would be created for the same row.  */
        if (aPayload.type === "INSERT" && !object && [_persistenceQueue operationCount] > 0 && anAttempt < 20)
        {
            window.setTimeout(function() { [self _applyPushPayload:aPayload attempt:anAttempt + 1]; }, 150);
            return;
        }

        /* 3. Truncated payload (the NOTIFY limit was hit): fetch exactly this
         *    row.  UPDATEs only for locally known objects, otherwise every
         *    client would fetch every row touched by bulk jobs.  */
        if (aPayload.truncated)
        {
            if (!object && aPayload.type !== "INSERT")
                return;

            var url = [self _URLStringForEntity:entity key:[entity pk] value:aPayload.pk fuzzy:NO];

            [CPURLConnection sendAsynchronousRequest:[CPURLRequest requestWithURL:url]
                                               queue:[CPOperationQueue mainQueue]
                                   completionHandler:function(aResponse, aData, anError)
            {
                if (anError || !aData)
                    return;

                try
                {
                    var rows = JSON.parse([aData rawString]);

                    if (rows && rows.length > 0)
                        [self _applyPushPayload:{ table: aPayload.table, pk: aPayload.pk, type: aPayload.type, data: rows[0] } attempt:0];
                }
                catch (e)
                {
                    CPLog.error("FSStore: truncation refresh error: " + e);
                }
            }];

            return;
        }

        /* 4. INSERT of an unknown row: hook it into matching live arrays.  */
        if (!object)
        {
            if (aPayload.type !== "INSERT")
                return;

            object = [[FSObject alloc] initWithEntity:entity];
            [object _setDataFromJSONObject:aPayload.data];
            [entity _registerObjectInPKCache:object];

            touched = [entity _applyRemoteChange:"INSERT" object:object];
            [entity _rearrangeControllersForArrays:touched object:nil];
            [self _postRemoteChange:"INSERT" entity:entity object:object pk:aPayload.pk];
            return;
        }

        /* 5. UPDATE (or INSERT of a known row): merge in place.  */
        [object _refreshDataFromJSONObject:aPayload.data];

        touched = (aPayload.type === "INSERT") ? [entity _applyRemoteChange:"INSERT" object:object] : [];
        [entity _rearrangeControllersForArrays:touched object:object];
        [self _postRemoteChange:aPayload.type entity:entity object:object pk:aPayload.pk];
    }
    catch (e)
    {
        CPLog.error("FSStore: error applying push payload: " + e);
    }
}

- (void)_postRemoteChange:(CPString)aType entity:(FSEntity)anEntity object:(id)anObject pk:(id)aPK
{
    var info = @{
        @"type": aType,
        @"table": [anEntity name],
        @"object": anObject,
        @"pk": aPK
    };

    [[CPNotificationCenter defaultCenter] postNotificationName:FSStoreDidApplyRemoteChangeNotification
                                                        object:self
                                                      userInfo:info];
}

#pragma mark Writes (serial queue)

- (void)insertObject:(id)anObject
{
    if (!anObject._changes)
        anObject._changes = [CPMutableDictionary dictionary];

    anObject._pendingInsert = YES;

    var request = [self requestForInsertingObjectInEntity:[anObject entity]];
    [request setHTTPBody:[anObject._changes toJSON]];

    [_persistenceQueue addOperation:[[FSRequestOperation alloc] initWithRequest:request object:anObject type:"INSERT"]];
}

- (void)writeChangesInObject:(id)anObject
{
    if (![anObject._changes count])
        return;

    /* Not yet inserted: the changes are sent once the INSERT has answered.  */
    if (anObject._pendingInsert || FSIsEmptyKey([anObject _primaryKeyValue]))
    {
        anObject._needsUpdateAfterInsert = YES;
        return;
    }

    var request = [self requestForUpdatingObject:anObject];
    [request setHTTPBody:[anObject._changes toJSON]];

    [_persistenceQueue addOperation:[[FSRequestOperation alloc] initWithRequest:request object:anObject type:"UPDATE"]];
}

- (void)deleteObject:(id)anObject
{
    if (FSIsEmptyKey([anObject _primaryKeyValue]))
        return;

    [_persistenceQueue addOperation:[[FSRequestOperation alloc] initWithRequest:[self requestForDeletingObject:anObject] object:anObject type:"DELETE"]];
}

#pragma mark Reads

- (CPArray)_objectsFromJSONString:(CPString)aString forEntity:(FSEntity)anEntity
{
    var objects = [];

    try
    {
        var json = JSON.parse(aString);

        for (var i = 0; json && i < json.length; i++)
            objects.push([self _processJSON:json[i] forEntity:anEntity]);
    }
    catch (e)
    {
        CPLog.error("FSStore: invalid JSON for " + [anEntity name] + ": " + e);
    }

    return objects;
}

- (id)fetchObjectsWithKey:(CPString)aKey equallingValue:(id)aValue inEntity:(FSEntity)anEntity options:(CPDictionary)someOptions
{
    [self registerEntity:anEntity];

    if (aKey == [anEntity pk])
    {
        var cached = [anEntity _registeredObjectForPK:aValue];

        if (cached)
            return [[FSMutableArray alloc] initWithArray:[cached] ofEntity:anEntity];
    }

    var isFuzzy = !!(someOptions && [someOptions objectForKey:"FSFuzzySearch"]),
        isAll = (aKey === "1" && aValue === "1"),
        request = [CPURLRequest requestWithURL:[self _URLStringForEntity:anEntity key:aKey value:aValue fuzzy:isFuzzy]],
        matcher = function(aCandidate)
        {
            if (isAll)
                return YES;

            var value = [aCandidate valueForKey:aKey];

            if (isFuzzy)
                return value !== nil && String(value).toLowerCase().indexOf(String(aValue).toLowerCase()) !== -1;

            return FSValuesEqual(value, aValue);
        };

    /* Synchronous path.  */
    if (someOptions && parseInt([someOptions objectForKey:"FSSynchronous"], 10))
    {
        var data = [CPURLConnection sendSynchronousRequest:request returningResponse:nil];

        if (!data)
            return nil;

        var result = [[FSMutableArray alloc] initWithArray:[self _objectsFromJSONString:[data rawString] forEntity:anEntity] ofEntity:anEntity];

        [anEntity _registerLiveArray:result withMatcher:matcher];

        return result;
    }

    /* Asynchronous path: return an empty array now and fill it later.  */
    var resultArray = [[FSMutableArray alloc] initWithArray:[] ofEntity:anEntity];

    [anEntity _registerLiveArray:resultArray withMatcher:matcher];

    [CPURLConnection sendAsynchronousRequest:request
                                       queue:[CPOperationQueue mainQueue]
                           completionHandler:function(aResponse, aData, anError)
    {
        if (anError || !aData)
            return;

        /* Set the content WITHOUT an INSERT: addObjectsFromArray: would POST
         * every loaded row again for arrays with defaults.  */
        [resultArray _setRemoteContent:[self _objectsFromJSONString:[aData rawString] forEntity:anEntity]];
        [anEntity _rearrangeControllersForArrays:[resultArray] object:nil];

        /* Only when this really was a fetch of ALL objects.  */
        if (anEntity.__ACForSpinner && isAll)
            [anEntity.__ACForSpinner setContent:resultArray];
    }];

    return resultArray;
}

- (id)_processJSON:(Object)aRow forEntity:(FSEntity)anEntity
{
    var pk = aRow[[anEntity pk]],
        object = [anEntity _registeredObjectForPK:pk];

    if (!object)
    {
        object = [[FSObject alloc] initWithEntity:anEntity];
        [object _setDataFromJSONObject:aRow];
        [anEntity _registerObjectInPKCache:object];
    }
    else
        [object _refreshDataFromJSONObject:aRow];

    return object;
}

- (CPArray)fetchAllObjectsInEntity:(FSEntity)anEntity
{
    return [self fetchObjectsWithKey:@"1" equallingValue:@"1" inEntity:anEntity options:nil];
}

/*!
    With a delegate (usually an FSMutableArray) the request is asynchronous
    and the delegate is returned; otherwise the result is fetched
    synchronously.
*/
- (CPArray)fetchObjectsForURLRequest:(CPURLRequest)aRequest inEntity:(FSEntity)anEntity requestDelegate:(id)aDelegate
{
    [self registerEntity:anEntity];

    var acceptAll = function() { return YES; };

    if (aDelegate)
    {
        if ([aDelegate isKindOfClass:[CPArray class]])
            [anEntity _registerLiveArray:aDelegate withMatcher:acceptAll];

        [CPURLConnection connectionWithRequest:aRequest delegate:aDelegate];

        return aDelegate;
    }

    var data = [CPURLConnection sendSynchronousRequest:aRequest returningResponse:nil],
        objects = data ? [self _objectsFromJSONString:[data rawString] forEntity:anEntity] : [],
        result = [[FSMutableArray alloc] initWithArray:objects ofEntity:anEntity];

    [anEntity _registerLiveArray:result withMatcher:acceptAll];

    return result;
}

/* Fetches one row synchronously as a raw JSON object (no FSObject).  */
- (Object)_fetchRowForEntity:(FSEntity)anEntity primaryKey:(id)aPK
{
    var request = [CPURLRequest requestWithURL:[self _URLStringForEntity:anEntity key:[anEntity pk] value:aPK fuzzy:NO]],
        data = [CPURLConnection sendSynchronousRequest:request returningResponse:nil];

    if (!data)
        return nil;

    try
    {
        var rows = JSON.parse([data rawString]);
        return (rows && rows.length) ? rows[0] : nil;
    }
    catch (e)
    {
        return nil;
    }
}

@end


#pragma mark - FSMutableArray live sync
/* Changes content WITHOUT INSERT/DELETE on the server (the change came from it).  */

@implementation FSMutableArray (FSLiveSync)

- (void)_setRemoteContent:(CPArray)someObjects
{
    [self _setRepresentedObject:someObjects];
}

- (void)_insertRemoteObject:(id)anObject
{
    var target = [[self _representedObject] copy];
    [target addObject:anObject];
    [self _setRepresentedObject:target];
}

- (void)_removeRemoteObject:(id)anObject
{
    var target = [[self _representedObject] copy];
    [target removeObjectIdenticalTo:anObject];
    [self _setRepresentedObject:target];
}

@end


#pragma mark - FSRequestOperation

@implementation FSRequestOperation : CPOperation
{
    CPURLRequest        _request;
    id                  _object;
    CPString            _type;
    BOOL                _opExecuting;
    BOOL                _opFinished;
    CPString            _data;
    int                 _statusCode;

    /* The changes that were sent with this request.  */
    CPDictionary        _sentChanges;
}

- (id)initWithRequest:(CPURLRequest)aRequest object:(id)anObject type:(CPString)aType
{
    self = [super init];

    if (self)
    {
        _request = aRequest;
        _object = anObject;
        _type = aType;
        _opExecuting = NO;
        _opFinished = NO;
        _statusCode = 0;
        _sentChanges = anObject._changes ? [anObject._changes copy] : [CPDictionary dictionary];
    }

    return self;
}

- (void)start
{
    if ([self isCancelled])
    {
        [self finish];
        return;
    }

    [self willChangeValueForKey:@"isExecuting"];
    _opExecuting = YES;
    [self didChangeValueForKey:@"isExecuting"];

    /* Requests are prepared when queued; an UPDATE queued while the INSERT
     * was in flight needs the now known primary key.  */
    if (_type !== "INSERT" && [_object respondsToSelector:@selector(_primaryKeyValue)])
    {
        var store = [[_object entity] store],
            fresh = (_type === "UPDATE") ? [store requestForUpdatingObject:_object] : [store requestForDeletingObject:_object];

        [fresh setHTTPBody:[_request HTTPBody]];
        _request = fresh;
    }

    [CPURLConnection connectionWithRequest:_request delegate:self];
}

- (BOOL)isConcurrent { return YES; }
- (BOOL)isExecuting { return _opExecuting; }
- (BOOL)isFinished { return _opFinished; }

- (void)connection:(CPURLConnection)aConnection didReceiveResponse:(CPURLResponse)aResponse
{
    if ([aResponse respondsToSelector:@selector(statusCode)])
        _statusCode = [aResponse statusCode];
}

- (void)connection:(CPURLConnection)aConnection didReceiveData:(CPString)aData
{
    _data = (_data || "") + aData;
}

- (void)connectionDidFinishLoading:(CPURLConnection)aConnection
{
    var json = nil;

    try
    {
        json = _data ? JSON.parse(_data) : nil;
    }
    catch (e)
    {
        /* Non-JSON answers are fine as long as the status is OK.  */
    }

    if (_statusCode >= 400 || (json && json.err))
        [self _failWithError:(json && json.err) ? json.err : ("HTTP " + _statusCode)];
    else if (_type === "INSERT")
        [self _didInsertWithResponse:json];
    else if (_type === "UPDATE")
        [self _didUpdateWithResponse:json];
    else if (_type === "DELETE")
        [[_object entity] _unregisterObjectForPK:[_object _primaryKeyValue]];

    [self finish];
}

- (void)connection:(CPURLConnection)aConnection didFailWithError:(id)anError
{
    [self _failWithError:anError];
    [self finish];
}

- (void)_failWithError:(id)anError
{
    CPLog.error("Fireside " + _type + " failed: " + anError);

    if (_type === "INSERT")
        _object._pendingInsert = NO;

    var info = @{ @"type": _type, @"object": _object, @"error": String(anError), @"statusCode": _statusCode };

    [[CPNotificationCenter defaultCenter] postNotificationName:FSStoreRequestDidFailNotification
                                                        object:[[_object entity] store]
                                                      userInfo:info];
}

/* Moves the values we sent from _changes to _data, keeping changes that were
 * made while the request was in flight.  */
- (void)_commitSentChangesWithServerValues:(Object)someServerValues
{
    var keys = [_sentChanges allKeys];

    for (var i = 0; i < keys.length; i++)
    {
        var key = keys[i],
            sent = [_sentChanges objectForKey:key],
            value = (someServerValues && someServerValues[key] !== undefined) ? someServerValues[key] : sent;

        [_object willChangeValueForKey:key];

        if (value === nil || value === [CPNull null])
            [_object._data removeObjectForKey:key];
        else
            [_object._data setObject:value forKey:key];

        if (_object._changes && [_object._changes objectForKey:key] === sent)
            [_object._changes removeObjectForKey:key];

        [_object didChangeValueForKey:key];
    }

    if (_object._changes && [_object._changes count] === 0)
        _object._changes = nil;
}

- (void)_didInsertWithResponse:(Object)json
{
    var entity = [_object entity],
        pkName = [entity pk];

    [self _commitSentChangesWithServerValues:nil];

    if (json && json.pk !== undefined && pkName)
    {
        [_object willChangeValueForKey:pkName];
        [_object._data setObject:json.pk forKey:pkName];
        [_object didChangeValueForKey:pkName];
    }

    [entity _registerObjectInPKCache:_object];
    _object._pendingInsert = NO;

    if (_object._needsUpdateAfterInsert)
    {
        _object._needsUpdateAfterInsert = NO;
        [[entity store] writeChangesInObject:_object];
    }
}

- (void)_didUpdateWithResponse:(Object)json
{
    /* Only merge real column values: answers like {"status": "ok"} must not
     * end up in the object.  */
    var entity = [_object entity],
        row = nil;

    if (json && typeof json === "object" && !json.length)
    {
        row = {};

        for (var key in json)
            if (json.hasOwnProperty(key) && [entity isColumn:key])
                row[key] = json[key];
    }

    [self _commitSentChangesWithServerValues:row];

    if (row)
        [_object _refreshDataFromJSONObject:row];
}

- (void)finish
{
    [self willChangeValueForKey:@"isExecuting"];
    [self willChangeValueForKey:@"isFinished"];
    _opExecuting = NO;
    _opFinished = YES;
    [self didChangeValueForKey:@"isExecuting"];
    [self didChangeValueForKey:@"isFinished"];
}

@end


#pragma mark - FSObject

@implementation FSObject : CPObject
{
    CPMutableDictionary _data;
    CPMutableDictionary _changes        @accessors(property=changes);
    CPMutableDictionary _formatters;
    FSEntity            _entity         @accessors(property=entity);

    BOOL                _pendingInsert;
    BOOL                _needsUpdateAfterInsert;
}

- (id)initWithEntity:(FSEntity)anEntity
{
    self = [super init];

    if (self)
    {
        _entity = anEntity;
        _data = [CPMutableDictionary dictionary];
    }

    return self;
}

- (id)_primaryKeyValue
{
    var pk = [_entity pk];
    return pk ? [_data objectForKey:pk] : nil;
}

- (BOOL)isInserted
{
    return !_pendingInsert && !FSIsEmptyKey([self _primaryKeyValue]);
}

#pragma mark Relationships

/* Reloads already loaded to-many relationships in the background.  */
- (void)refreshLoadedRelationships
{
    var rels = [_entity relationships];

    for (var i = 0; i < rels.length; i++)
    {
        var rel = rels[i];

        if ([rel isToMany])
            [rel _refetchCachedArrayForKey:[self valueForKey:[rel bindingColumn] || [_entity pk]]];
    }
}

/* Drops loaded relationships; they are fetched again on next access.  */
- (void)invalidateLoadedRelationships
{
    var rels = [_entity relationships];

    for (var i = 0; i < rels.length; i++)
        [rels[i] _dropCacheForKey:[self valueForKey:[rels[i] bindingColumn] || [_entity pk]]];
}

/* Re-reads the row from the server; the object itself stays the same instance.  */
- (void)reload
{
    var row = [[_entity store] _fetchRowForEntity:_entity primaryKey:[self _primaryKeyValue]];

    if (row)
        [self _refreshDataFromJSONObject:row];
}

#pragma mark Data

- (void)_refreshDataFromJSONObject:(Object)aJSONObject
{
    if (!aJSONObject)
        return;

    for (var key in aJSONObject)
    {
        if (!aJSONObject.hasOwnProperty(key))
            continue;

        var value = aJSONObject[key],
            current = [_data objectForKey:key];

        if (value === nil || value === undefined)
        {
            if (current !== nil && current !== undefined)
            {
                [self willChangeValueForKey:key];
                [_data removeObjectForKey:key];
                [self didChangeValueForKey:key];
            }
        }
        else if (!FSValuesEqual(value, current))
        {
            [self willChangeValueForKey:key];
            [_data setObject:value forKey:key];
            [self didChangeValueForKey:key];
        }
    }
}

- (void)_setDataFromJSONObject:(Object)aJSONObject
{
    _data = [CPMutableDictionary dictionary];

    for (var key in aJSONObject)
        if (aJSONObject.hasOwnProperty(key) && aJSONObject[key] !== nil && aJSONObject[key] !== undefined)
            [_data setObject:aJSONObject[key] forKey:key];
}

- (CPDictionary)dictionary
{
    var dictionary = [CPMutableDictionary dictionaryWithDictionary:_data];

    if (_changes)
        [dictionary addEntriesFromDictionary:_changes];

    return dictionary;
}

/* 0 = column, 1 = relationship, CPNotFound = neither  */
- (int)typeOfKey:(CPString)aKey
{
    if ([_entity isColumn:aKey])
        return 0;

    if ([_entity relationshipWithName:aKey])
        return 1;

    return CPNotFound;
}

- (id)_rawValueForColumn:(CPString)aKey
{
    if (_changes && [_changes containsKey:aKey])
        return [_changes objectForKey:aKey];

    return [_data objectForKey:aKey];
}

- (id)valueForKey:(CPString)aKey synchronous:(BOOL)runSynced
{
    var type = [self typeOfKey:aKey];

    if (type === 0)
    {
        var value = [self _rawValueForColumn:aKey];

        if (value === [CPNull null])
            value = nil;

        var formatter = [self formatterForColumnName:aKey] || [_entity formatterForColumnName:aKey];

        if (formatter)
            return [formatter objectValueForString:value error:nil];

        if ([_entity isNumericColumn:aKey])
        {
            if (value === nil || value === "")
                return nil;

            var number = parseFloat(value);
            return isNaN(number) ? nil : [CPNumber numberWithFloat:number];
        }

        if (value && ![value isKindOfClass:[CPString class]])
        {
            if ([value isKindOfClass:[CPArray class]] && [value count])
                value = value[0];

            if ([value respondsToSelector:@selector(stringValue)])
                value = [value stringValue];
        }

        return value;
    }

    if (type === 1)
    {
        var rel = [_entity relationshipWithName:aKey],
            bindingColumn = [rel bindingColumn] || [_entity pk],
            isFuzzy = ([rel type] == FSRelationshipTypeFuzzy),
            isToMany = [rel isToMany],
            options = [CPMutableDictionary dictionary],
            key = [self valueForKey:bindingColumn];

        if (isFuzzy)
            [options setObject:"1" forKey:"FSFuzzySearch"];

        if (!isToMany || runSynced || [rel runSynced])
            [options setObject:"1" forKey:"FSSynchronous"];

        var results = [rel fetchObjectsForKey:key options:options];

        if (!isToMany)
            return (results && [results count]) ? [results objectAtIndex:0] : nil;

        if (results && [results respondsToSelector:@selector(setDefaults:)])
        {
            [results setDefaults:rel._targetColumn ? [CPDictionary dictionaryWithObject:key forKey:rel._targetColumn] : @{}];
            [results setKvoKey:aKey];
            [results setKvoOwner:self];
        }

        return results;
    }

    var selector = CPSelectorFromString(aKey);

    if (selector && [self respondsToSelector:selector])
        return [self performSelector:selector];

    var delegate = [_entity delegate];

    if (delegate && [delegate respondsToSelector:@selector(entity:valueForKey:synchronous:)])
        return [delegate entity:_entity valueForKey:aKey synchronous:runSynced];

    CPLog.warn("Key " + aKey + " is not a column in entity " + [_entity name]);

    return nil;
}

- (id)valueForKey:(CPString)aKey
{
    return [self valueForKey:aKey synchronous:NO];
}

- (void)setValue:(id)aValue forKey:(CPString)aKey
{
    var type = [self typeOfKey:aKey];

    if (type !== 0)
    {
        var setter = CPSelectorFromString("set" + aKey.charAt(0).toUpperCase() + aKey.substring(1) + ":"),
            delegate = [_entity delegate];

        if ([self respondsToSelector:setter])
            [self performSelector:setter withObject:aValue];
        else if (delegate && [delegate respondsToSelector:@selector(entity:setValue:forKey:object:)])
            [delegate entity:_entity setValue:aValue forKey:aKey object:self];
        else if (type === CPNotFound)
            CPLog.warn("Cannot set " + aKey + ": not a column in entity " + [_entity name]);

        return;
    }

    var formatter = [self formatterForColumnName:aKey] || [_entity formatterForColumnName:aKey],
        newValue = (aValue === nil || aValue === undefined) ? [CPNull null] : aValue;

    if (formatter && newValue !== [CPNull null])
        newValue = [formatter stringForObjectValue:newValue];

    if (FSValuesEqual([self _rawValueForColumn:aKey], newValue) ||
        (newValue === [CPNull null] && [self _rawValueForColumn:aKey] === nil))
        return;

    if (!_changes)
        _changes = [CPMutableDictionary dictionary];

    [self willChangeValueForKey:aKey];
    [_changes setObject:newValue forKey:aKey];
    [self didChangeValueForKey:aKey];

    [[_entity store] writeChangesInObject:self];

    /* A changed column may change the result of any relationship.  */
    if (![_entity isOptimisticColumn:aKey])
    {
        var rels = [_entity relationships];

        for (var i = 0; i < rels.length; i++)
        {
            [rels[i] _invalidateCache];
            [self willChangeValueForKey:[rels[i] name]];
            [self didChangeValueForKey:[rels[i] name]];
        }
    }
}

- (id)valueForKeyPath:(CPString)aKeyPath
{
    var dot = aKeyPath.indexOf(".");

    if (dot === -1)
        return [self valueForKey:aKeyPath];

    var value = [self valueForKey:aKeyPath.substring(0, dot) synchronous:YES];

    return value ? [value valueForKeyPath:aKeyPath.substring(dot + 1)] : nil;
}

- (void)setFormatter:(CPFormatter)aFormatter forColumnName:(CPString)aName
{
    if (!_formatters)
        _formatters = [CPMutableDictionary dictionary];

    [_formatters setObject:aFormatter forKey:aName];
}

- (CPFormatter)formatterForColumnName:(CPString)aName
{
    return [_formatters objectForKey:aName];
}

- (CPString)description
{
    return "<FSObject " + [_entity name] + " " + [[self dictionary] toJSON] + ">";
}

@end
