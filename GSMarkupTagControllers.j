/* -*-objc-*-
   GSMarkupTagControllers.j - <objectController>, <treeController>,
   <dictionaryController>, <userDefaultsController>, <viewController>,
   <windowController>

   Author: Daniel Boehringer

   This library is free software; you can redistribute it and/or
   modify it under the terms of the GNU Library General Public
   License as published by the Free Software Foundation; either
   version 2 of the License, or (at your option) any later version.
*/

/*
 * Content is usually connected with an outlet (content="#CPOwner.person")
 * or a binding (valueBinding / contentBinding ...).  sortDescriptor="a,b"
 * and filterPredicate="p" work as for <arrayController>.
 */

@import "GSMarkupTagObjectAdditions.j"

function GSControllerSpecs()
{
    return [
        GSAttr(@"editable",                         GSMarkupBoolAttribute,      @selector(setEditable:)),
        GSAttr(@"automaticallyPreparesContent",     GSMarkupBoolAttribute,      @selector(setAutomaticallyPreparesContent:)),
        GSAttr(@"objectClass",                      GSMarkupStringAttribute,    function(aController, aName)
        {
            var aClass = CPClassFromString(aName);

            if (aClass)
                [aController setObjectClass:aClass];
            else
                CPLog.warn("Unknown objectClass '" + aName + "'");
        }),
        GSAttr(@"preservesSelection",               GSMarkupBoolAttribute,      @selector(setPreservesSelection:)),
        GSAttr(@"avoidsEmptySelection",             GSMarkupBoolAttribute,      @selector(setAvoidsEmptySelection:)),
        GSAttr(@"selectsInsertedObjects",           GSMarkupBoolAttribute,      @selector(setSelectsInsertedObjects:)),
        GSAttr(@"alwaysUsesMultipleValuesMarker",   GSMarkupBoolAttribute,      @selector(setAlwaysUsesMultipleValuesMarker:))
    ];
}


@implementation GSMarkupTagObjectController : GSMarkupTagObject

+ (CPString)tagName
{
    return @"objectController";
}

+ (Class)platformObjectClass
{
    return [CPObjectController class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat(GSControllerSpecs());
}

@end


/*
 * <treeController id="tree" childrenKeyPath="children" leafKeyPath="isLeaf"
 *                 countKeyPath="childCount" content="#CPOwner.rootNodes"/>
 */
@implementation GSMarkupTagTreeController : GSMarkupTagObjectController

+ (CPString)tagName
{
    return @"treeController";
}

+ (Class)platformObjectClass
{
    return [CPTreeController class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"childrenKeyPath",  GSMarkupStringAttribute, @selector(setChildrenKeyPath:)),
        GSAttr(@"leafKeyPath",      GSMarkupStringAttribute, @selector(setLeafKeyPath:)),
        GSAttr(@"countKeyPath",     GSMarkupStringAttribute, @selector(setCountKeyPath:))
    ]);
}

@end


/* <dictionaryController id="dict" valueBinding="#CPOwner.settings"/>  */
@implementation GSMarkupTagDictionaryController : GSMarkupTagObjectController

+ (CPString)tagName
{
    return @"dictionaryController";
}

+ (Class)platformObjectClass
{
    return [CPDictionaryController class];
}

@end


/*
 * <userDefaultsController id="defaults"/>   the shared controller
 * Bind with valueBinding="defaults.values.someKey".
 */
@implementation GSMarkupTagUserDefaultsController : GSMarkupTagObject

+ (CPString)tagName
{
    return @"userDefaultsController";
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"appliesImmediately", GSMarkupBoolAttribute, @selector(setAppliesImmediately:))
    ]);
}

- (id)allocPlatformObject
{
    return [CPUserDefaultsController sharedUserDefaultsController];
}

- (id)initPlatformObject:(id)aController
{
    return aController;
}

@end


/*
 * <viewController id="detail" title="Details" instanceOf="MyViewController">
 *     <vbox> ... </vbox>
 * </viewController>
 */
@implementation GSMarkupTagViewController : GSMarkupTagObject

+ (CPString)tagName
{
    return @"viewController";
}

+ (Class)platformObjectClass
{
    return [CPViewController class];
}

+ (BOOL)useInstanceOfAttribute
{
    return YES;
}

+ (CPArray)localizableAttributes
{
    return [@"title"];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"title", GSMarkupLocalizedAttribute, @selector(setTitle:))
    ]);
}

- (id)initPlatformObject:(id)aController
{
    aController = [aController init];

    var content = [self tagContent],
        view = content.length ? [content[0] platformObject] : nil;

    if ([view isKindOfClass:[CPView class]])
        [aController setView:view];

    return aController;
}

@end


/*
 * <windowController id="inspector" instanceOf="InspectorController"
 *                   shouldCloseDocument="no">
 *     <window ...> ... </window>
 * </windowController>
 */
@implementation GSMarkupTagWindowController : GSMarkupTagObject

+ (CPString)tagName
{
    return @"windowController";
}

+ (Class)platformObjectClass
{
    return [CPWindowController class];
}

+ (BOOL)useInstanceOfAttribute
{
    return YES;
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"shouldCloseDocument", GSMarkupBoolAttribute, @selector(setShouldCloseDocument:))
    ]);
}

- (id)initPlatformObject:(id)aController
{
    var content = [self tagContent],
        window = content.length ? [content[0] platformObject] : nil;

    if ([window isKindOfClass:[CPWindow class]])
        return [aController initWithWindow:window];

    return [aController init];
}

@end
