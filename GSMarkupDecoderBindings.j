/* -*-objc-*-
   GSMarkupDecoderBindings.j - binding attributes of tags

   Author: Daniel Boehringer (2012)

   This library is free software; you can redistribute it and/or
   modify it under the terms of the GNU Library General Public
   License as published by the Free Software Foundation; either
   version 2 of the License, or (at your option) any later version.
*/

/*
 * Binding attributes have the form  xxxBinding="object.key.path".  A path
 * starting with "#" refers to the external name table (e.g. "#CPOwner"),
 * otherwise to an object with that id in the same file.
 *
 *   valueBinding     the "main" binding; its meaning depends on the view:
 *                      table/outline view  -> content of an (tree) array controller
 *                      arrayController     -> contentArray
 *                      popUpButton         -> selectedTag
 *                      collectionView      -> value (= content) + selectionIndexes
 *                      everything else     -> value
 *   itemsBinding     the items of popups, combo boxes and segmented controls
 *   <name>Binding    any other binding, e.g. enabledBinding, hiddenBinding,
 *                    editableBinding, toolTipBinding, fontBinding ...
 *
 * Options: continuousBinding="YES", nullPlaceholder="...",
 * valueTransformer="TransformerName" (apply to valueBinding).
 */

@import "GSMarkupDecoder.j"

@class GSComboBoxTagValue
@class FSArrayController
@class GSMarkupTagTableColumn

/* Attributes ending in "Binding" that are options, not bindings.  */
var GSBindingOptionAttributes = { "continuousBinding": YES, "viewBasedBindings": YES };


@implementation GSMarkupDecoder (Bindings)

- (void)_bind:(CPString)aBinding ofObject:(id)anObject toPath:(CPString)aPath options:(CPDictionary)someOptions
{
    var parts = GSSplitObjectPath(aPath);

    if (!parts[1])
    {
        CPLog.warn("GSMarkupDecoder: binding '" + aBinding + "' needs a key path, got '" + aPath + "'");
        return;
    }

    var target = [self _getObjectForIdString:parts[0]];

    if (!target)
    {
        CPLog.warn("GSMarkupDecoder: binding '" + aBinding + "': unknown object '" + parts[0] + "'");
        return;
    }

    [anObject bind:aBinding toObject:target withKeyPath:parts[1] options:someOptions];
}

- (CPDictionary)_valueBindingOptionsForTag:(GSMarkupTagObject)aTag
{
    var attributes = [aTag attributes],
        options = [CPMutableDictionary dictionary];

    if ([aTag boolValueForAttribute:@"continuousBinding"] === 1)
        [options setObject:YES forKey:CPContinuouslyUpdatesValueBindingOption];

    if ([attributes objectForKey:@"nullPlaceholder"] !== nil)
        [options setObject:[aTag localizedStringValueForAttribute:@"nullPlaceholder"] forKey:CPNullPlaceholderBindingOption];

    if ([attributes objectForKey:@"valueTransformer"])
        [options setObject:[attributes objectForKey:@"valueTransformer"] forKey:CPValueTransformerNameBindingOption];

    return [options count] ? options : nil;
}

#pragma mark - itemsBinding

/* "controller.arrangedObjects.title": items show "title", tagged by the
 * controller's primary key when it has one.  */
- (void)_processItemsBinding:(CPString)aPath ofTag:(GSMarkupTagObject)aTag
{
    var components = aPath.split(".");

    if (components.length < 2)
        return;

    var count = components.length,
        controller = [self _getObjectForIdString:components.slice(0, Math.max(1, count - 2)).join(".")],
        itemsFace = components[count - 1],
        valueFace = [controller respondsToSelector:@selector(pk)] ? [controller pk] : nil,
        platformObject = [aTag platformObject];

    if ([platformObject isKindOfClass:[CPPopUpButton class]])
    {
        if (itemsFace && valueFace)
            [platformObject bind:@"itemArray" toObject:controller withKeyPath:@"arrangedObjects." + itemsFace options:@{ @"valueFace": valueFace }];
    }
    else if ([platformObject isKindOfClass:[CPSegmentedControl class]])
    {
        if ([[aTag attributes] objectForKey:@"mask"])
        {
            /* Bit mask bound to a value of the selection (used by ARGOS).  */
            var maskTarget = [self _getObjectForIdString:components.slice(0, Math.max(1, count - 3)).join(".")];
            [platformObject bind:@"mask" toObject:maskTarget withKeyPath:components.slice(2).join(".") options:nil];
        }
        else if (itemsFace && valueFace)
            [platformObject bind:@"segments" toObject:controller withKeyPath:@"arrangedObjects." + itemsFace options:@{ @"valueFace": valueFace }];
    }
    else if ([platformObject isKindOfClass:[GSComboBoxTagValue class]])
        [platformObject bind:CPContentBinding toObject:controller withKeyPath:@"arrangedObjects." + itemsFace
                     options:valueFace ? @{ @"valueFace": valueFace } : nil];
    else if ([platformObject isKindOfClass:[CPComboBox class]])
        [platformObject bind:CPContentValuesBinding toObject:controller withKeyPath:@"arrangedObjects." + itemsFace options:nil];
    else
        CPLog.warn("GSMarkupDecoder: itemsBinding is not supported by " + CPStringFromClass([platformObject class]));
}

#pragma mark - valueBinding

- (void)_bindColumnsOfTag:(GSMarkupTagObject)aTag toController:(id)aController
{
    var columns = [aTag content];

    for (var i = 0; i < columns.length; i++)
    {
        var column = columns[i];

        if (![column isKindOfClass:[GSMarkupTagTableColumn class]])
            continue;

        var identifier = [[column attributes] objectForKey:@"identifier"],
            keyPath = [[column attributes] objectForKey:@"keyPath"] || identifier;

        if (!keyPath)
            continue;

        [[column platformObject] bind:CPValueBinding
                             toObject:aController
                          withKeyPath:@"arrangedObjects." + keyPath
                              options:[self _valueBindingOptionsForTag:column]];
    }
}

- (void)_processValueBinding:(CPString)aPath ofTag:(GSMarkupTagObject)aTag
{
    var platformObject = [aTag platformObject];

    if ([platformObject isKindOfClass:[CPOutlineView class]])
    {
        var treeController = [self _getObjectForIdString:aPath];

        [platformObject bind:@"content" toObject:treeController withKeyPath:@"arrangedObjects" options:nil];
        [platformObject bind:@"selectionIndexPaths" toObject:treeController withKeyPath:@"selectionIndexPaths" options:nil];
        [self _bindColumnsOfTag:aTag toController:treeController];
        return;
    }

    if ([platformObject isKindOfClass:[CPTableView class]])
    {
        var controller = [self _getObjectForIdString:aPath];

        if (!controller)
        {
            CPLog.warn("GSMarkupDecoder: tableView valueBinding: unknown controller '" + aPath + "'");
            return;
        }

        if ([aTag boolValueForAttribute:@"viewBasedBindings"] === 1)
        {
            [platformObject bind:@"content" toObject:controller withKeyPath:@"arrangedObjects" options:nil];
            [platformObject bind:@"selectionIndexes" toObject:controller withKeyPath:@"selectionIndexes" options:nil];
        }
        else
            [self _bindColumnsOfTag:aTag toController:controller];

        controller.__tableViewForSpinner = platformObject;
        return;
    }

    var binding = CPValueBinding;

    if ([platformObject isKindOfClass:[FSArrayController class]])
        binding = @"contentArray";
    else if ([platformObject isKindOfClass:[CPPopUpButton class]])
        binding = @"selectedTag";

    [self _bind:binding ofObject:platformObject toPath:aPath options:[self _valueBindingOptionsForTag:aTag]];

    if ([platformObject isKindOfClass:[CPCollectionView class]])
    {
        /* Also bind the selection: "ctrl.arrangedObjects" ->
         * "ctrl.selectionIndexes" on the same object.  */
        var components = aPath.split("."),
            selectionPath = components[0] + "." + (components.length > 2 ? components.slice(1, components.length - 1).join(".") + "." : "") + "selectionIndexes";

        [self _bind:@"selectionIndexes" ofObject:platformObject toPath:selectionPath options:nil];
    }
}

#pragma mark - Other attributes

- (void)_processFormatterOfTag:(GSMarkupTagObject)aTag
{
    var attributes = [aTag attributes],
        formatterClass = CPClassFromString([attributes objectForKey:@"formatterClass"]);

    if (!formatterClass)
    {
        CPLog.warn("GSMarkupDecoder: unknown formatterClass '" + [attributes objectForKey:@"formatterClass"] + "'");
        return;
    }

    var displayFormat = [attributes objectForKey:@"displayFormat"],
        editingFormat = [attributes objectForKey:@"editingFormat"],
        emptyIsValid = [aTag boolValueForAttribute:@"emptyIsValid"] === 1,
        formatter;

    if ((displayFormat || editingFormat) && [formatterClass respondsToSelector:@selector(formatterWithDisplayFormat:editingFormat:emptyIsValid:)])
        formatter = [formatterClass formatterWithDisplayFormat:displayFormat editingFormat:editingFormat emptyIsValid:emptyIsValid];
    else
        formatter = [[formatterClass alloc] init];

    [[aTag platformObject] setFormatter:formatter];
}

- (void)_postprocessForBindings:(CPArray)someTags
{
    for (var i = 0; i < someTags.length; i++)
    {
        var tag = someTags[i];

        if (![tag isKindOfClass:[GSMarkupTagObject class]])
            continue;

        var attributes = [tag attributes],
            keys = [attributes allKeys],
            path;

        if (path = [attributes objectForKey:@"itemsBinding"])
            [self _processItemsBinding:path ofTag:tag];

        if (path = [attributes objectForKey:@"valueBinding"])
            [self _processValueBinding:path ofTag:tag];

        /* Generic <name>Binding attributes.  */
        for (var j = 0; j < keys.length; j++)
        {
            var key = keys[j],
                match = /^(.+)Binding$/.exec(key);

            if (!match || key === @"valueBinding" || key === @"itemsBinding" || GSBindingOptionAttributes[key])
                continue;

            var platformObject = [tag platformObject];

            if (platformObject)
                [self _bind:match[1] ofObject:platformObject toPath:[attributes objectForKey:key] options:nil];
        }

        if (path = [attributes objectForKey:@"filterPredicate"])
        {
            var controller = [tag platformObject];

            if ([controller respondsToSelector:@selector(setFilterPredicate:)])
            {
                [controller setClearsFilterPredicateOnInsertion:NO];
                [controller setFilterPredicate:[self _getObjectForIdString:path]];
            }
        }

        if ([attributes objectForKey:@"formatterClass"])
            [self _processFormatterOfTag:tag];

        [self _postprocessForBindings:[tag content]];
    }
}

@end
