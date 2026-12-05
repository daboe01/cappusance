/* -*-objc-*-
   GSMarkupTagFireside.j - Fireside tags: <entity>, <column>,
   <relationship>, <arrayController>

   Author: Daniel Boehringer

   This library is free software; you can redistribute it and/or
   modify it under the terms of the GNU Library General Public
   License as published by the Free Software Foundation; either
   version 2 of the License, or (at your option) any later version.
*/

/*
 * <entities>
 *   <entity id="invoices" store="#CPOwner.store">
 *     <column name="id" primaryKey="yes"/>
 *     <column name="amount" numeric="yes"/>
 *     <column name="note" optimistic="yes"/>    (no relationship refresh on change)
 *     <relationship name="items" target="invoice_items" targetColumn="invoice_id"
 *                   bindingColumn="id" type="toMany|toOne|fuzzy" runSynced="no"/>
 *   </entity>
 * </entities>
 *
 * <arrayController id="ctrl" entity="invoices" autoFetch="yes"
 *                  sortDescriptor="byDate,byName" filterPredicate="active"
 *                  avoidsEmptySelection="yes" preservesSelection="yes"
 *                  selectsInsertedObjects="yes" clearsFilterPredicateOnInsertion="no"/>
 *
 * entity="invoices@2" gives the controller its own copy of the entity (same
 * data, independent live arrays).
 */

@import <AppKit/CPArrayController.j>
@import "GSMarkupTagObjectAdditions.j"
@import "Fireside.j"

@implementation GSMarkupColumn : GSMarkupTagObject

+ (CPString)tagName
{
    return @"column";
}

- (CPString)name
{
    return [_attributes objectForKey:@"name"];
}

- (BOOL)isPK
{
    return [self boolValueForAttribute:@"primaryKey"] === 1;
}

- (BOOL)isNumeric
{
    return [self boolValueForAttribute:@"numeric"] === 1;
}

- (BOOL)isOptimistic
{
    return [self boolValueForAttribute:@"optimistic"] === 1;
}

- (id)allocPlatformObject
{
    return nil;
}

@end


@implementation GSMarkupRelationship : GSMarkupTagObject

+ (CPString)tagName
{
    return @"relationship";
}

- (CPString)name            { return [_attributes objectForKey:@"name"]; }
- (CPString)target          { return [_attributes objectForKey:@"target"]; }
- (CPString)targetColumn    { return [_attributes objectForKey:@"targetColumn"]; }
- (CPString)bindingColumn   { return [_attributes objectForKey:@"bindingColumn"]; }
- (BOOL)runSynced           { return [self boolValueForAttribute:@"runSynced"] === 1; }

- (BOOL)isToMany
{
    return [_attributes objectForKey:@"type"] === @"toMany";
}

- (FSRelationshipType)relationshipType
{
    switch ([_attributes objectForKey:@"type"])
    {
        case @"toMany": return FSRelationshipTypeToMany;
        case @"fuzzy":  return FSRelationshipTypeFuzzy;
        default:        return FSRelationshipTypeToOne;
    }
}

- (id)allocPlatformObject
{
    return nil;
}

@end


@implementation GSMarkupEntity : GSMarkupTagObject

+ (CPString)tagName
{
    return @"entity";
}

+ (Class)platformObjectClass
{
    return [FSEntity class];
}

- (id)initPlatformObject:(id)anEntity
{
    var store = [_attributes objectForKey:@"store"];

    if ([store isKindOfClass:[CPString class]])
    {
        CPLog.warn("<entity id=\"" + [_attributes objectForKey:@"id"] + "\">: store '" + store + "' could not be resolved");
        store = nil;
    }

    anEntity = [anEntity initWithName:[_attributes objectForKey:@"id"] andStore:store];

    var columns = [CPMutableSet set],
        primaryKey = nil,
        content = [self tagContent];

    for (var i = 0; i < content.length; i++)
    {
        var tag = content[i];

        if ([tag isKindOfClass:[GSMarkupColumn class]])
        {
            var name = [tag name];

            if ([tag isPK])
            {
                if (primaryKey)
                    [CPException raise:CPInvalidArgumentException reason:@"Duplicate PK " + name + ": " + primaryKey + " already is the primary key"];

                primaryKey = name;
            }

            if ([tag isNumeric])
                [anEntity addNumericColumn:name];

            if ([tag isOptimistic])
                [anEntity addOptimisticColumn:name];

            [columns addObject:name];
        }
        else if ([tag isKindOfClass:[GSMarkupRelationship class]])
        {
            /* The target is the entity's name for now; the decoder replaces
             * it with the entity once all entities are known.  */
            var relationship = [[FSRelationship alloc] initWithName:[tag name] source:anEntity andTargetEntity:[tag target]];

            if ([tag bindingColumn])
                [relationship setBindingColumn:[tag bindingColumn]];

            if ([tag targetColumn])
                [relationship setTargetColumn:[tag targetColumn]];

            [relationship setType:[tag relationshipType]];
            [relationship setRunSynced:[tag runSynced]];

            [anEntity addRelationship:relationship];
        }
    }

    [anEntity setColumns:columns];

    if (primaryKey)
        [anEntity setPk:primaryKey];

    /* Register after the primary key is known.  */
    if (store)
        [store registerEntity:anEntity];

    return anEntity;
}

@end


var FSSharedUndoManager = nil;

@implementation FSArrayController : CPArrayController
{
    FSEntity        _entity     @accessors(readonly, getter=entity);
    CPDictionary    _defaultDict;
}

+ (CPUndoManager)sharedUndoManager
{
    if (!FSSharedUndoManager)
        FSSharedUndoManager = [[CPUndoManager alloc] init];

    return FSSharedUndoManager;
}

- (CPString)pk
{
    return [_entity pk];
}

- (void)setEntity:(FSEntity)anEntity
{
    if ([anEntity isKindOfClass:[CPString class]])
    {
        CPLog.warn("FSArrayController: setEntity: expects an FSEntity, got the name '" + anEntity + "'");
        return;
    }

    _entity = anEntity;

    if (!anEntity)
        return;

    anEntity.__ACForSpinner = self;

    /* Live sync: the entity rearranges us when pushed changes arrive (the
     * selection is preserved).  */
    [anEntity _registerController:self];
}

- (void)selectObjectWithPK:(id)aPK
{
    var object = [_entity objectWithPK:aPK];

    [self setSelectedObjects:object ? [object] : []];
}

- (id)selectedObject
{
    var selection = [self selectedObjects];
    return [selection count] ? [selection objectAtIndex:0] : nil;
}

- (id)_defaultNewObject
{
    return [_entity createObjectWithDictionary:_defaultDict];
}

- (void)setContent:(id)aValue
{
    if (_entity && (!aValue || (aValue.hasOwnProperty('_proxyObject') && ![aValue._proxyObject isKindOfClass:[CPArray class]])))
        aValue = [_entity _arrayForArray:[] withDefaults:_defaultDict];

    if ([aValue respondsToSelector:@selector(defaults)])
        _defaultDict = [[aValue defaults] copy];

    [super setContent:aValue];
}

- (BOOL)hasSelection
{
    return [[self selectedObjects] count] > 0;
}

- (BOOL)hasSingleRowSelection
{
    return [[self selectedObjects] count] === 1;
}

- (BOOL)hasTwoRowsSelected
{
    return [[self selectedObjects] count] === 2;
}

- (void)addObject:(id)anObject
{
    if (_entity && ![anObject isKindOfClass:[FSObject class]])
        anObject = [_entity createObjectWithDictionary:anObject];

    [super addObject:anObject];
}

/* Fixes inserting into an empty controller.  */
- (void)insertObject:(id)anObject atArrangedObjectIndex:(int)anIndex
{
    [super insertObject:anObject atArrangedObjectIndex:MAX(0, anIndex)];
}

#pragma mark Undo

- (CPUndoManager)undoManager
{
    return [[self class] sharedUndoManager];
}

/* Used by FSTableColumn for undoable edits.  */
- (void)setValue:(id)aNewValue target:(id)aTarget forKeyPath:(CPString)aKeyPath oldValue:(id)anOldValue
{
    [aTarget setValue:aNewValue forKeyPath:aKeyPath];
    [[[self undoManager] prepareWithInvocationTarget:self] setValue:anOldValue target:aTarget forKeyPath:aKeyPath oldValue:aNewValue];
}

- (void)_insertObjects:(CPArray)someObjects undoManager:(CPUndoManager)anUndoManager
{
    var inserted = [];

    for (var i = 0, count = [someObjects count]; i < count; i++)
    {
        var object = [_entity createObjectWithDictionary:[[someObjects objectAtIndex:i] dictionary]];

        inserted.push(object);
        [self addObject:object];
    }

    [[anUndoManager prepareWithInvocationTarget:self] _removeObjects:inserted undoManager:anUndoManager];
}

- (void)_removeObjects:(CPArray)someObjects undoManager:(CPUndoManager)anUndoManager
{
    [[anUndoManager prepareWithInvocationTarget:self] _insertObjects:someObjects undoManager:anUndoManager];
    [self removeObjects:someObjects];
}

- (void)remove:(id)aSender
{
    var undoManager = [self undoManager],
        selection = [self selectedObjects];

    if (undoManager && _entity && [selection count])
        [[undoManager prepareWithInvocationTarget:self] _insertObjects:[selection copy] undoManager:undoManager];

    [super remove:aSender];
}

- (void)undo
{
    [[self undoManager] undo];
}

- (void)redo
{
    [[self undoManager] redo];
}

#pragma mark Reloading

/*! Drops cached relationship results and re-reads the contentArray binding.  */
- (void)reload
{
    [[FSRelationship relationshipsWithTargetEntity:_entity] makeObjectsPerformSelector:@selector(_invalidateCache)];

    var binderClass = [[self class] respondsToSelector:@selector(_binderClassForBinding:)] ? [[self class] _binderClassForBinding:@"contentArray"] : nil,
        binding = binderClass ? [binderClass getBinding:@"contentArray" forObject:self] : nil;

    if (binding)
        [binding setValueFor:@"contentArray"];
}

/*!
    Reloads all objects asynchronously with fresh objects: the PK cache is
    cleared, so the selection is lost.
*/
- (void)fullyReloadAsync
{
    [self fullyReloadAsyncKeepingCache:NO];
}

/*!
    Reloads all objects asynchronously.  With aFlag = YES existing objects
    are reused and merged with the fresh data (the selection survives).
*/
- (void)fullyReloadAsyncKeepingCache:(BOOL)aFlag
{
    var entity = _entity,
        store = [entity store];

    if (!entity || !store)
        return;

    var array = [[FSMutableArray alloc] initWithArray:[] ofEntity:entity];

    [array setKvoMethod:@selector(setContent:)];
    [array setKvoOwner:self];

    if (!aFlag)
        [entity _invalidatePKCache];

    [self setContent:array];

    if (self.__tableViewForSpinner && [self.__tableViewForSpinner respondsToSelector:@selector(_startAnimation:)])
        [self.__tableViewForSpinner _startAnimation:self];

    [store fetchObjectsForURLRequest:[store requestForAddressingAllObjectsInEntity:entity] inEntity:entity requestDelegate:array];
}

@end


@implementation GSMarkupArrayController : GSMarkupTagObject

+ (CPString)tagName
{
    return @"arrayController";
}

+ (Class)platformObjectClass
{
    return [FSArrayController class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"automaticallyRearrangesObjects",   GSMarkupBoolAttribute, @selector(setAutomaticallyRearrangesObjects:)),
        GSAttr(@"clearsFilterPredicateOnInsertion", GSMarkupBoolAttribute, @selector(setClearsFilterPredicateOnInsertion:)),
        GSAttr(@"avoidsEmptySelection",             GSMarkupBoolAttribute, @selector(setAvoidsEmptySelection:)),
        GSAttr(@"preservesSelection",               GSMarkupBoolAttribute, @selector(setPreservesSelection:)),
        GSAttr(@"selectsInsertedObjects",           GSMarkupBoolAttribute, @selector(setSelectsInsertedObjects:)),
        GSAttr(@"alwaysUsesMultipleValuesMarker",   GSMarkupBoolAttribute, @selector(setAlwaysUsesMultipleValuesMarker:)),
        GSAttr(@"editable",                         GSMarkupBoolAttribute, @selector(setEditable:))
    ]);
}

- (id)initPlatformObject:(id)aController
{
    aController = [aController init];

    [aController setAutomaticallyRearrangesObjects:YES];
    [aController setClearsFilterPredicateOnInsertion:NO];
    [aController setObjectClass:[FSObject class]];

    /* The entity is set by the decoder once all entities are known.  */
    return aController;
}

@end
