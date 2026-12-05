/*
 * FSMutableArray.j
 *
 * A mutable array whose content lives in a backing array (the "represented
 * object") and whose mutations are mirrored to the database through the
 * entity: inserting creates rows, removing deletes them.
 *
 * Fireside: yet another restful ORM mapper for cappuccino
 * (C) 2017-2025 by Daniel Böhringer
 */

@import <Foundation/Foundation.j>

@class FSEntity
@class FSObject

/*
 * Cappuccino raises when observers are added to plain arrays.  Bindings in
 * Cappusance occasionally observe arrays directly (e.g. a to-many
 * relationship bound as content), so this is turned into a no-op.
 */
@implementation CPArray (KeyValueObservingFix)

- (void)addObserver:(id)anObserver forKeyPath:(CPString)aKeyPath options:(CPKeyValueObservingOptions)anOptions context:(id)aContext
{
}

- (void)removeObserver:(id)anObserver forKeyPath:(CPString)aKeyPath
{
}

@end


@implementation FSMutableArray : CPMutableArray
{
    FSEntity        _entity     @accessors(property=entity);
    CPArray         _proxyObject;

    /* Values added to every object inserted through this array (e.g. the
     * foreign key of a to-many relationship).  */
    CPDictionary    _defaults   @accessors(property=defaults);

    /* KVO owner notified when the content is replaced asynchronously.  */
    CPString        _kvoKey     @accessors(property=kvoKey);
    id              _kvoOwner   @accessors(property=kvoOwner);
    SEL             _kvoMethod  @accessors(property=kvoMethod);

    CPString        _receivedData;
}

/* An FSMutableArray is a JS array with an isa, like every CPArray.  */
+ (id)alloc
{
    var array = [];

    array.isa = self;

    var ivars = class_copyIvarList(self),
        count = ivars.length;

    while (count--)
        array[ivar_getName(ivars[count])] = nil;

    return array;
}

- (id)initWithArray:(CPArray)anArray ofEntity:(FSEntity)anEntity
{
    self = [super init];

    if (self)
    {
        _proxyObject = anArray ? anArray : [];
        _entity = anEntity;
    }

    return self;
}

- (id)copy
{
    return [_proxyObject copy];
}

- (CPArray)_representedObject
{
    return _proxyObject;
}

- (void)_setRepresentedObject:(CPArray)anArray
{
    [_proxyObject setArray:anArray || []];
}

#pragma mark - Primitive accessors

- (unsigned)count
{
    return [_proxyObject count];
}

- (id)objectAtIndex:(unsigned)anIndex
{
    return [_proxyObject objectAtIndex:anIndex];
}

- (CPArray)objectsAtIndexes:(CPIndexSet)theIndexes
{
    return [_proxyObject objectsAtIndexes:theIndexes];
}

- (int)indexOfObject:(id)anObject inRange:(CPRange)aRange
{
    var end = MIN(CPMaxRange(aRange), [self count]),
        shouldIsEqual = anObject && !!anObject.isa;

    for (var index = aRange.location; index < end; ++index)
    {
        var object = _proxyObject[index];

        if (anObject === object || (shouldIsEqual && object && object.isa && [anObject isEqual:object]))
            return index;
    }

    return CPNotFound;
}

- (int)indexOfObject:(id)anObject
{
    return [self indexOfObject:anObject inRange:CPMakeRange(0, [self count])];
}

- (int)indexOfObjectIdenticalTo:(id)anObject inRange:(CPRange)aRange
{
    var end = MIN(CPMaxRange(aRange), [self count]);

    for (var index = aRange.location; index < end; ++index)
        if (anObject === _proxyObject[index])
            return index;

    return CPNotFound;
}

- (int)indexOfObjectIdenticalTo:(id)anObject
{
    return [self indexOfObjectIdenticalTo:anObject inRange:CPMakeRange(0, [self count])];
}

/*
 * CPArray implements many methods directly on the underlying JS array,
 * which for us is always empty.  Forward them to the represented array.
 */
- (id)firstObject                                   { return [_proxyObject firstObject]; }
- (id)lastObject                                    { return [_proxyObject lastObject]; }
- (BOOL)containsObject:(id)anObject                 { return [self indexOfObject:anObject] !== CPNotFound; }
- (BOOL)containsObjectIdenticalTo:(id)anObject      { return [self indexOfObjectIdenticalTo:anObject] !== CPNotFound; }
- (CPEnumerator)objectEnumerator                    { return [_proxyObject objectEnumerator]; }
- (CPEnumerator)reverseObjectEnumerator             { return [_proxyObject reverseObjectEnumerator]; }
- (id)valueForKey:(CPString)aKey                    { return [_proxyObject valueForKey:aKey]; }
- (id)valueForKeyPath:(CPString)aKeyPath            { return [_proxyObject valueForKeyPath:aKeyPath]; }
- (CPArray)filteredArrayUsingPredicate:(CPPredicate)aPredicate { return [_proxyObject filteredArrayUsingPredicate:aPredicate]; }
- (CPArray)sortedArrayUsingDescriptors:(CPArray)someDescriptors { return [_proxyObject sortedArrayUsingDescriptors:someDescriptors]; }
- (CPArray)arrayByAddingObject:(id)anObject         { return [_proxyObject arrayByAddingObject:anObject]; }
- (CPArray)arrayByAddingObjectsFromArray:(CPArray)anArray { return [_proxyObject arrayByAddingObjectsFromArray:anArray]; }
- (CPArray)subarrayWithRange:(CPRange)aRange        { return [_proxyObject subarrayWithRange:aRange]; }
- (CPString)componentsJoinedByString:(CPString)aString { return [_proxyObject componentsJoinedByString:aString]; }
- (void)makeObjectsPerformSelector:(SEL)aSelector   { [_proxyObject makeObjectsPerformSelector:aSelector]; }
- (void)makeObjectsPerformSelector:(SEL)aSelector withObject:(id)anObject { [_proxyObject makeObjectsPerformSelector:aSelector withObject:anObject]; }
- (BOOL)isEqualToArray:(CPArray)anArray             { return [_proxyObject isEqualToArray:anArray]; }
- (CPString)description                             { return [_proxyObject description]; }

#pragma mark - Database backed mutation

- (id)_addToDBObject:(id)anObject
{
    if (_defaults)
    {
        if ([anObject isKindOfClass:[CPDictionary class]])
            [anObject addEntriesFromDictionary:_defaults];
        else if ([anObject isKindOfClass:[FSObject class]])
        {
            if (!anObject._changes)
                anObject._changes = [CPMutableDictionary dictionary];

            [anObject._changes addEntriesFromDictionary:_defaults];
        }
    }

    return [_entity insertObject:anObject];
}

- (void)_deleteObjectsFromDB:(CPArray)someObjects
{
    if (!_entity)
        return;

    for (var i = 0, count = [someObjects count]; i < count; i++)
        [_entity deleteObject:someObjects[i]];
}

- (void)addObject:(id)anObject
{
    [self insertObject:anObject atIndex:[self count]];
}

- (void)addObjectsFromArray:(CPArray)anArray
{
    var count = [anArray count];

    if (count)
        [self insertObjects:anArray atIndexes:[CPIndexSet indexSetWithIndexesInRange:CPMakeRange([self count], count)]];
}

- (void)insertObject:(id)anObject atIndex:(unsigned)anIndex
{
    [self insertObjects:[anObject] atIndexes:[CPIndexSet indexSetWithIndex:anIndex]];
}

- (void)insertObjects:(CPArray)theObjects atIndexes:(CPIndexSet)theIndexes
{
    var target = [_proxyObject copy],
        inserted = [];

    for (var i = 0, count = [theObjects count]; i < count; i++)
    {
        var object = theObjects[i];
        inserted.push(_entity ? [self _addToDBObject:object] : object);
    }

    [target insertObjects:inserted atIndexes:theIndexes];
    [self _setRepresentedObject:target];
}

- (void)removeObject:(id)anObject
{
    [self removeObject:anObject inRange:CPMakeRange(0, [self count])];
}

- (void)removeObject:(id)anObject inRange:(CPRange)aRange
{
    var indexes = [CPIndexSet indexSet],
        end = MIN(CPMaxRange(aRange), [self count]);

    for (var i = aRange.location; i < end; i++)
    {
        var object = _proxyObject[i];

        if (object === anObject || (anObject && anObject.isa && object && object.isa && [anObject isEqual:object]))
            [indexes addIndex:i];
    }

    if ([indexes count])
        [self removeObjectsAtIndexes:indexes];
}

- (void)removeObjectIdenticalTo:(id)anObject
{
    var index = [self indexOfObjectIdenticalTo:anObject];

    if (index !== CPNotFound)
        [self removeObjectAtIndex:index];
}

- (void)removeObjectsInArray:(CPArray)theObjects
{
    var indexes = [CPIndexSet indexSet];

    for (var i = 0, count = [theObjects count]; i < count; i++)
    {
        var index = [self indexOfObjectIdenticalTo:theObjects[i]];

        if (index !== CPNotFound)
            [indexes addIndex:index];
    }

    if ([indexes count])
        [self removeObjectsAtIndexes:indexes];
}

- (void)removeLastObject
{
    var count = [self count];

    if (count)
        [self removeObjectAtIndex:count - 1];
}

- (void)removeAllObjects
{
    var count = [self count];

    if (count)
        [self removeObjectsAtIndexes:[CPIndexSet indexSetWithIndexesInRange:CPMakeRange(0, count)]];
}

- (void)removeObjectAtIndex:(unsigned)anIndex
{
    [self removeObjectsAtIndexes:[CPIndexSet indexSetWithIndex:anIndex]];
}

- (void)removeObjectsAtIndexes:(CPIndexSet)theIndexes
{
    var target = [_proxyObject copy];

    [self _deleteObjectsFromDB:[_proxyObject objectsAtIndexes:theIndexes]];
    [target removeObjectsAtIndexes:theIndexes];
    [self _setRepresentedObject:target];
}

- (void)replaceObjectAtIndex:(unsigned)anIndex withObject:(id)anObject
{
    [self replaceObjectsAtIndexes:[CPIndexSet indexSetWithIndex:anIndex] withObjects:[anObject]];
}

- (void)replaceObjectsAtIndexes:(CPIndexSet)theIndexes withObjects:(CPArray)theObjects
{
    var target = [_proxyObject copy];

    [target replaceObjectsAtIndexes:theIndexes withObjects:theObjects];
    [self _setRepresentedObject:target];
}

- (void)sortUsingFunction:(Function)aFunction context:(id)aContext
{
    var target = [_proxyObject copy];

    [target sortUsingFunction:aFunction context:aContext];
    [self _setRepresentedObject:target];
}

- (void)sortUsingDescriptors:(CPArray)someDescriptors
{
    var target = [_proxyObject copy];

    [target sortUsingDescriptors:someDescriptors];
    [self _setRepresentedObject:target];
}

#pragma mark - Asynchronous loading (CPURLConnection delegate)

- (void)connection:(CPURLConnection)aConnection didReceiveData:(CPString)aData
{
    _receivedData = (_receivedData || "") + aData;
}

- (void)connection:(CPURLConnection)aConnection didFailWithError:(id)anError
{
    CPLog.error("FSMutableArray: loading " + [_entity name] + " failed: " + anError);
    _receivedData = nil;
    [self _stopSpinner];
}

- (void)connectionDidFinishLoading:(CPURLConnection)aConnection
{
    var json = nil;

    try
    {
        json = JSON.parse(_receivedData || "[]");
    }
    catch (e)
    {
        CPLog.error("FSMutableArray: invalid JSON for " + [_entity name] + ": " + e);
    }

    _receivedData = nil;

    var objects = [],
        store = [_entity store];

    if (json && json.length)
    {
        for (var i = 0; i < json.length; i++)
            objects.push([store _processJSON:json[i] forEntity:_entity]);
    }

    if (_kvoKey && _kvoOwner)
        [_kvoOwner willChangeValueForKey:_kvoKey];

    [self _setRepresentedObject:objects];

    if (_kvoKey && _kvoOwner)
        [_kvoOwner didChangeValueForKey:_kvoKey];

    if (_kvoMethod && _kvoOwner)
        [_kvoOwner performSelector:_kvoMethod withObject:self];

    [self _stopSpinner];
}

- (void)_stopSpinner
{
    var controller = _entity ? _entity.__ACForSpinner : nil,
        tableView = controller ? controller.__tableViewForSpinner : nil;

    if (tableView && [tableView respondsToSelector:@selector(_stopAnimation:)])
        [tableView _stopAnimation:self];
}

@end
