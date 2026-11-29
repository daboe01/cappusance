/* -*-objc-*-
   GSMarkupTagTextField.j - <textField>, <secureTextField>, <searchField>,
   <tokenField>, <comboBox>, <comboBoxTagValue>

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * <textField placeholder="Name" editable="yes" selectable="yes" bezeled="yes"
 *            bezelStyle="square|rounded" bordered="no" drawsBackground="yes"
 *            backgroundColor="white" sendsActionOnEndEditing="yes">initial text</textField>
 */

@import "GSMarkupTagControl.j"

@implementation GSMarkupTagTextField : GSMarkupTagControl

+ (CPString)tagName
{
    return @"textField";
}

+ (Class)platformObjectClass
{
    return [CPTextField class];
}

+ (CPArray)localizableAttributes
{
    return [@"placeholder", @"toolTip"];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"placeholder",                  GSMarkupLocalizedAttribute, @selector(setPlaceholderString:)),
        GSAttr(@"bezeled",                      GSMarkupBoolAttribute,      @selector(setBezeled:)),
        GSAttr(@"bezelStyle",                   GSMarkupEnumAttribute,      @selector(setBezelStyle:), {
            "square": GSConstant("CPTextFieldSquareBezel"), "rounded": GSConstant("CPTextFieldRoundedBezel") }),
        GSAttr(@"bordered",                     GSMarkupBoolAttribute,      @selector(setBordered:)),
        GSAttr(@"drawsBackground",              GSMarkupBoolAttribute,      @selector(setDrawsBackground:)),
        GSAttr(@"allowsEditingTextAttributes",  GSMarkupBoolAttribute,      @selector(setAllowsEditingTextAttributes:)),
        GSAttr(@"importsGraphics",              GSMarkupBoolAttribute,      @selector(setImportsGraphics:))
    ]);
}

- (id)initPlatformObject:(id)aPlatformObject
{
    aPlatformObject = [super initPlatformObject:aPlatformObject];

    /* Editable, selectable and bezeled unless told otherwise.  */
    [aPlatformObject setEditable:[self boolValueForAttribute:@"editable"] !== 0];
    [aPlatformObject setSelectable:[self boolValueForAttribute:@"selectable"] !== 0];
    [aPlatformObject setSendsActionOnEndEditing:[self boolValueForAttribute:@"sendsActionOnEndEditing"] === 1];
    [aPlatformObject setBezeled:YES];

    var text = [self textContent] || [_attributes objectForKey:@"stringValue"];

    if (text)
        [aPlatformObject setStringValue:text];

    return aPlatformObject;
}

@end


@implementation GSMarkupTagSecureTextField : GSMarkupTagTextField

+ (CPString)tagName
{
    return @"secureTextField";
}

+ (Class)platformObjectClass
{
    return [CPSecureTextField class];
}

@end


/*
 * <searchField autosaveName="recentSearches" maximumRecents="10"
 *              sendsWholeSearchString="yes" sendsSearchStringImmediately="no"/>
 */
@implementation GSMarkupTagSearchField : GSMarkupTagTextField

+ (CPString)tagName
{
    return @"searchField";
}

+ (Class)platformObjectClass
{
    return [CPSearchField class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"autosaveName",                 GSMarkupStringAttribute,    @selector(setRecentsAutosaveName:)),
        GSAttr(@"maximumRecents",               GSMarkupIntAttribute,       @selector(setMaximumRecents:)),
        GSAttr(@"sendsWholeSearchString",       GSMarkupBoolAttribute,      @selector(setSendsWholeSearchString:)),
        GSAttr(@"sendsSearchStringImmediately", GSMarkupBoolAttribute,      @selector(setSendsSearchStringImmediately:))
    ]);
}

- (id)postInitPlatformObject:(id)aPlatformObject
{
    aPlatformObject = [super postInitPlatformObject:aPlatformObject];

    /* Older Cappuccino versions need this to create the search buttons.  */
    if ([aPlatformObject respondsToSelector:@selector(_init)])
        [aPlatformObject _init];

    return aPlatformObject;
}

@end


/* <tokenField tokenSeparators=", " completionDelay="0.5"/>  */
@implementation GSMarkupTagTokenField : GSMarkupTagTextField

+ (CPString)tagName
{
    return @"tokenField";
}

+ (Class)platformObjectClass
{
    return [CPTokenField class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"completionDelay", GSMarkupFloatAttribute, @selector(setCompletionDelay:))
    ]);
}

- (id)initPlatformObject:(id)aPlatformObject
{
    [self setDefaultValue:@"29" forAttribute:@"height"];

    aPlatformObject = [super initPlatformObject:aPlatformObject];

    var separators = [self stringValueForAttribute:@"tokenSeparators"] || @" ";
    [aPlatformObject setTokenizingCharacterSet:[CPCharacterSet characterSetWithCharactersInString:separators]];

    return aPlatformObject;
}

@end


#pragma mark - Combo boxes

var GSComboBoxCompletionTest = function(anObject, anIndex, aContext)
{
    return String(anObject).toLowerCase().indexOf(String(aContext).toLowerCase()) === 0;
};

var GSComboBoxEqualityTest = function(anObject, anIndex, aContext)
{
    return anObject == aContext;
};

/* Data source for combo boxes with static <comboBoxItem>s.  */
@implementation _GSComboBoxDS : CPObject
{
    CPArray _items;
}

- (id)init
{
    self = [super init];

    if (self)
        _items = [];

    return self;
}

- (void)addItemWithTitle:(CPString)aTitle
{
    _items.push(aTitle);
}

- (CPInteger)numberOfItemsInComboBox:(CPComboBox)aComboBox
{
    return _items.length;
}

- (id)comboBox:(CPComboBox)aComboBox objectValueForItemAtIndex:(CPInteger)anIndex
{
    return _items[anIndex];
}

- (CPUInteger)comboBox:(CPComboBox)aComboBox indexOfItemWithStringValue:(CPString)aString
{
    var index = _items.indexOf(aString);
    return index === -1 ? CPNotFound : index;
}

- (CPString)comboBox:(CPComboBox)aComboBox completedString:(CPString)aString
{
    var index = [_items indexOfObjectPassingTest:GSComboBoxCompletionTest context:aString];
    return index !== CPNotFound ? _items[index] : nil;
}

- (id)initWithCoder:(CPCoder)aCoder
{
    self = [self init];

    if (self)
        _items = [aCoder decodeObjectForKey:@"_GSComboBoxDS_items"] || [];

    return self;
}

- (void)encodeWithCoder:(CPCoder)aCoder
{
    [aCoder encodeObject:_items forKey:@"_GSComboBoxDS_items"];
}

@end


/*
 * <comboBox completes="yes" numberOfVisibleItems="8">
 *     <comboBoxItem title="Red" tag="1"/> ...
 * </comboBox>
 *
 * Items may also come from itemsBinding.
 */
@implementation GSMarkupTagComboBox : GSMarkupTagTextField

+ (CPString)tagName
{
    return @"comboBox";
}

+ (Class)platformObjectClass
{
    return [CPComboBox class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"completes",            GSMarkupBoolAttribute,  @selector(setCompletes:)),
        GSAttr(@"numberOfVisibleItems", GSMarkupIntAttribute,   @selector(setNumberOfVisibleItems:)),
        GSAttr(@"buttonBordered",       GSMarkupBoolAttribute,  @selector(setButtonBordered:)),
        GSAttr(@"hasVerticalScroller",  GSMarkupBoolAttribute,  @selector(setHasVerticalScroller:)),
        GSAttr(@"forceSelection",       GSMarkupBoolAttribute,  @selector(setForceSelection:))
    ]);
}

- (id)initPlatformObject:(id)aPlatformObject
{
    aPlatformObject = [super initPlatformObject:aPlatformObject];

    var items = [self tagContent];

    if (items.length)
    {
        var dataSource = [[_GSComboBoxDS alloc] init];

        /* Titles and tags, used by GSComboBoxTagValue's binders.  */
        aPlatformObject._items = [];
        aPlatformObject._realObjectValues = [];

        for (var i = 0; i < items.length; i++)
        {
            var attributes = [items[i] attributes],
                title = [items[i] localizedStringValueForAttribute:@"title"] || @"";

            [dataSource addItemWithTitle:title];
            aPlatformObject._items.push(title);
            aPlatformObject._realObjectValues.push([attributes objectForKey:@"tag"] || @"");
        }

        [aPlatformObject setUsesDataSource:YES];
        [aPlatformObject setDataSource:dataSource];
        [aPlatformObject setObjectValue:@""];
    }

    return aPlatformObject;
}

@end


/* Static item of a combo box.  */
@implementation GSMarkupTagComboBoxItem : GSMarkupTagObject

+ (CPString)tagName
{
    return @"comboBoxItem";
}

+ (CPArray)localizableAttributes
{
    return [@"title"];
}

@end


/*
 * A combo box that shows titles but whose value is a tag (e.g. a foreign
 * key): <comboBoxTagValue itemsBinding="ctrl.arrangedObjects.name"
 *                        valueBinding="other.selection.ctrl_id"/>
 */
@implementation GSMarkupTagComboBoxTagValue : GSMarkupTagComboBox

+ (CPString)tagName
{
    return @"comboBoxTagValue";
}

+ (Class)platformObjectClass
{
    return [GSComboBoxTagValue class];
}

- (id)initPlatformObject:(id)aPlatformObject
{
    aPlatformObject = [super initPlatformObject:aPlatformObject];
    [aPlatformObject setCompletes:YES];

    return aPlatformObject;
}

@end


@implementation _CPComboTagContentBinder : _CPComboBoxContentBinder

- (void)setValueFor:(CPString)aBinding
{
    var destination = [self._info objectForKey:CPObservedObjectKey],
        valueKey = [[self._info objectForKey:CPOptionsKey] objectForKey:@"valueFace"];

    self._source._realObjectValues = valueKey ? [destination valueForKeyPath:@"arrangedObjects." + valueKey] : [];

    [super setValueFor:aBinding];
}

@end


@implementation _CPComboTagValueBinder : _CPTextFieldValueBinder

/* title -> tag  */
- (id)reverseTransformValue:(id)aValue withOptions:(CPDictionary)someOptions
{
    var index = [self._source._items indexOfObjectPassingTest:GSComboBoxEqualityTest context:aValue];
    return index !== CPNotFound ? self._source._realObjectValues[index] : nil;
}

/* tag -> title  */
- (id)transformValue:(id)aValue withOptions:(CPDictionary)someOptions
{
    var index = [self._source._realObjectValues indexOfObjectPassingTest:GSComboBoxEqualityTest context:aValue];
    return index !== CPNotFound ? self._source._items[index] : nil;
}

@end


@implementation GSComboBoxTagValue : CPComboBox
{
    CPArray _realObjectValues;
}

+ (Class)_binderClassForBinding:(CPString)aBinding
{
    if (aBinding === CPContentBinding || aBinding === CPContentValuesBinding)
        return [_CPComboTagContentBinder class];

    if (aBinding === CPValueBinding)
        return [_CPComboTagValueBinder class];

    return [super _binderClassForBinding:aBinding];
}

@end
