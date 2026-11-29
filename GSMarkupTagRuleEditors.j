/* -*-objc-*-
   GSMarkupTagRuleEditors.j - <ruleEditor>, <predicateEditor>,
   <predicateEditorRowTemplate>

   Author: Daniel Boehringer

   This library is free software; you can redistribute it and/or
   modify it under the terms of the GNU Library General Public
   License as published by the Free Software Foundation; either
   version 2 of the License, or (at your option) any later version.
*/

@import "GSMarkupTagControl.j"

/*
 * <ruleEditor delegate="#CPOwner" editable="yes" nestingMode="single|list|compound|simple"
 *             canRemoveAllRows="no" allowsEmptyCompoundRows="no" rowHeight="26"/>
 */
@implementation GSMarkupTagRuleEditor : GSMarkupTagControl

+ (CPString)tagName
{
    return @"ruleEditor";
}

+ (Class)platformObjectClass
{
    return [CPRuleEditor class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"editable",                 GSMarkupBoolAttribute,  @selector(setEditable:)),
        GSAttr(@"nestingMode",              GSMarkupEnumAttribute,  @selector(setNestingMode:), {
            "single": GSConstant("CPRuleEditorNestingModeSingle"),
            "list": GSConstant("CPRuleEditorNestingModeList"),
            "compound": GSConstant("CPRuleEditorNestingModeCompound"),
            "simple": GSConstant("CPRuleEditorNestingModeSimple") }),
        GSAttr(@"canRemoveAllRows",         GSMarkupBoolAttribute,  @selector(setCanRemoveAllRows:)),
        GSAttr(@"allowsEmptyCompoundRows",  GSMarkupBoolAttribute,  @selector(setAllowsEmptyCompoundRows:)),
        GSAttr(@"rowHeight",                GSMarkupFloatAttribute, @selector(setRowHeight:))
    ]);
}

- (id)initPlatformObject:(id)anEditor
{
    [self setDefaultValue:@"400" forAttribute:@"width"];
    [self setDefaultValue:@"100" forAttribute:@"height"];

    return [super initPlatformObject:anEditor];
}

@end


/*
 * <predicateEditor valueBinding="ctrl.filterPredicate">
 *     <predicateEditorRowTemplate compoundTypes="and,or,not"/>
 *     <predicateEditorRowTemplate leftKeyPaths="name,city"
 *                                 operators="==,!=,contains,beginsWith"
 *                                 rightType="string"/>
 *     <predicateEditorRowTemplate leftKeyPaths="status" operators="=="
 *                                 rightValues="open,closed"/>
 * </predicateEditor>
 *
 * rightType: string, integer, double, date, bool.
 * operators: == != < <= > >= contains beginsWith endsWith like matches in.
 */
@implementation GSMarkupTagPredicateEditor : GSMarkupTagRuleEditor

+ (CPString)tagName
{
    return @"predicateEditor";
}

+ (Class)platformObjectClass
{
    return [CPPredicateEditor class];
}

- (id)initPlatformObject:(id)anEditor
{
    anEditor = [super initPlatformObject:anEditor];

    var templates = [],
        content = [self tagContent];

    for (var i = 0; i < content.length; i++)
    {
        var template = [content[i] platformObject];

        if ([template isKindOfClass:[CPPredicateEditorRowTemplate class]])
            templates.push(template);
    }

    if (templates.length)
        [anEditor setRowTemplates:templates];

    return anEditor;
}

@end


function GSSplitList(aString)
{
    return aString ? aString.split(",").map(function(s) { return s.replace(/^\s+|\s+$/g, ""); }).filter(function(s) { return s.length; }) : [];
}

@implementation GSMarkupTagPredicateEditorRowTemplate : GSMarkupTagObject

+ (CPString)tagName
{
    return @"predicateEditorRowTemplate";
}

+ (Class)platformObjectClass
{
    return [CPPredicateEditorRowTemplate class];
}

+ (Object)operatorValues
{
    return {
        "==": GSConstant("CPEqualToPredicateOperatorType"),
        "!=": GSConstant("CPNotEqualToPredicateOperatorType"),
        "<": GSConstant("CPLessThanPredicateOperatorType"),
        "<=": GSConstant("CPLessThanOrEqualToPredicateOperatorType"),
        ">": GSConstant("CPGreaterThanPredicateOperatorType"),
        ">=": GSConstant("CPGreaterThanOrEqualToPredicateOperatorType"),
        "contains": GSConstant("CPContainsPredicateOperatorType"),
        "beginsWith": GSConstant("CPBeginsWithPredicateOperatorType"),
        "endsWith": GSConstant("CPEndsWithPredicateOperatorType"),
        "like": GSConstant("CPLikePredicateOperatorType"),
        "matches": GSConstant("CPMatchesPredicateOperatorType"),
        "in": GSConstant("CPInPredicateOperatorType")
    };
}

- (id)initPlatformObject:(id)aTemplate
{
    var compoundTypes = GSSplitList([_attributes objectForKey:@"compoundTypes"]);

    if (compoundTypes.length)
    {
        var compoundValues = { "and": GSConstant("CPAndPredicateType"), "or": GSConstant("CPOrPredicateType"), "not": GSConstant("CPNotPredicateType") };

        return [aTemplate initWithCompoundTypes:compoundTypes.map(function(aName) { return compoundValues[aName]; })];
    }

    var leftExpressions = GSSplitList([_attributes objectForKey:@"leftKeyPaths"]).map(function(aKeyPath)
        {
            return [CPExpression expressionForKeyPath:aKeyPath];
        }),
        operatorValues = [[self class] operatorValues],
        operators = GSSplitList([_attributes objectForKey:@"operators"] || @"==").map(function(anOperator)
        {
            return operatorValues[anOperator];
        }).filter(function(anOperator) { return anOperator !== undefined; }),
        modifier = GSConstant("CPDirectPredicateModifier") || 0,
        rightValues = GSSplitList([_attributes objectForKey:@"rightValues"]);

    if (rightValues.length)
    {
        return [aTemplate initWithLeftExpressions:leftExpressions
                                 rightExpressions:rightValues.map(function(aValue) { return [CPExpression expressionForConstantValue:aValue]; })
                                         modifier:modifier
                                        operators:operators
                                          options:0];
    }

    var rightTypes = {
            "string": GSConstant("CPStringAttributeType"),
            "integer": GSConstant("CPInteger32AttributeType", "CPInteger16AttributeType"),
            "double": GSConstant("CPDoubleAttributeType"),
            "date": GSConstant("CPDateAttributeType"),
            "bool": GSConstant("CPBooleanAttributeType")
        },
        rightType = rightTypes[[_attributes objectForKey:@"rightType"] || @"string"];

    return [aTemplate initWithLeftExpressions:leftExpressions
                 rightExpressionAttributeType:rightType
                                     modifier:modifier
                                    operators:operators
                                      options:0];
}

@end
