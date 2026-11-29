/* -*-objc-*-
   GSMarkupTagPickers.j - <datePicker>, <colorWell>, <segmentedControl>,
   <segmentedControlItem>, <webView>

   Author: Daniel Boehringer

   This library is free software; you can redistribute it and/or
   modify it under the terms of the GNU Library General Public
   License as published by the Free Software Foundation; either
   version 2 of the License, or (at your option) any later version.
*/

@import "GSMarkupTagControl.j"

#pragma mark - Date picker

/*
 * <datePicker style="textual|graphical" hm="yes" locale="de_DE"
 *             elements="yearMonthDay|hourMinute|hourMinuteSecond|yearMonth|timeZone|era"
 *             mode="single|range" minDate="2020-01-01" maxDate="2030-12-31"
 *             backgroundColor="white" bezeled="yes" bordered="no"/>
 *
 * locale defaults to de_DE for compatibility with existing applications;
 * locale="current" uses the browser's locale.
 */
@implementation GSMarkupTagDatePicker : GSMarkupTagControl

+ (CPString)tagName
{
    return @"datePicker";
}

+ (Class)platformObjectClass
{
    return [CPDatePicker class];
}

+ (Object)elementValues
{
    return {
        "yearMonthDay": GSConstant("CPYearMonthDayDatePickerElementFlag"),
        "yearMonth": GSConstant("CPYearMonthDatePickerElementFlag"),
        "era": GSConstant("CPEraDatePickerElementFlag"),
        "hourMinute": GSConstant("CPHourMinuteDatePickerElementFlag"),
        "hourMinuteSecond": GSConstant("CPHourMinuteSecondDatePickerElementFlag"),
        "timeZone": GSConstant("CPTimeZoneDatePickerElementFlag")
    };
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"elements", GSMarkupMaskAttribute,  @selector(setDatePickerElements:), [self elementValues]),
        GSAttr(@"mode",     GSMarkupEnumAttribute,  @selector(setDatePickerMode:), {
            "single": GSConstant("CPSingleDateMode"), "range": GSConstant("CPRangeDateMode") }),
        GSAttr(@"bezeled",  GSMarkupBoolAttribute,  @selector(setBezeled:)),
        GSAttr(@"bordered", GSMarkupBoolAttribute,  @selector(setBordered:)),
        GSAttr(@"minDate",  GSMarkupStringAttribute, function(aPicker, aString) { [aPicker setMinDate:[[CPDate alloc] initWithString:aString]]; }),
        GSAttr(@"maxDate",  GSMarkupStringAttribute, function(aPicker, aString) { [aPicker setMaxDate:[[CPDate alloc] initWithString:aString]]; }),
        GSAttr(@"textFont", GSMarkupFontAttribute,  @selector(setTextFont:))
    ]);
}

- (id)initPlatformObject:(id)aPicker
{
    var style = [_attributes objectForKey:@"style"];

    if (style === @"textual")
    {
        [self setDefaultValue:([self boolValueForAttribute:@"hm"] === 1 ? @"160" : @"120") forAttribute:@"width"];
        [self setDefaultValue:@"29" forAttribute:@"height"];
    }
    else if (style === @"graphical")
    {
        [self setDefaultValue:@"150" forAttribute:@"width"];
        [self setDefaultValue:@"150" forAttribute:@"height"];
    }

    aPicker = [super initPlatformObject:aPicker];

    var localeIdentifier = [_attributes objectForKey:@"locale"] || @"de_DE",
        locale = (localeIdentifier === @"current") ? [CPLocale currentLocale] : [[CPLocale alloc] initWithLocaleIdentifier:localeIdentifier];

    [aPicker setLocale:locale];

    var elements = GSConstant("CPYearMonthDayDatePickerElementFlag");

    if (style === @"textual")
    {
        [aPicker setDatePickerStyle:CPTextFieldAndStepperDatePickerStyle];

        if ([self boolValueForAttribute:@"hm"] === 1)
            elements |= GSConstant("CPHourMinuteDatePickerElementFlag");

        [aPicker setDatePickerElements:elements];
    }
    else if (style === @"graphical")
    {
        [aPicker setDatePickerStyle:GSConstant("CPClockAndCalendarDatePickerStyle")];
        [aPicker setDatePickerElements:GSConstant("CPYearMonthDatePickerElementFlag")];
        [aPicker setBackgroundColor:[self colorValueForAttribute:@"backgroundColor"] || [CPColor whiteColor]];
    }

    return aPicker;
}

- (id)postInitPlatformObject:(id)aPicker
{
    aPicker = [super postInitPlatformObject:aPicker];

    /* Older Cappuccino versions build the subviews lazily here.  */
    if ([aPicker respondsToSelector:@selector(_init)])
        [aPicker _init];

    return aPicker;
}

@end


#pragma mark - Colour well

/* <colorWell color="#336699" bordered="yes" action="colorChanged:" target="#CPOwner"/>  */
@implementation GSMarkupTagColorWell : GSMarkupTagControl

+ (CPString)tagName
{
    return @"colorWell";
}

+ (Class)platformObjectClass
{
    return [CPColorWell class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"color",    GSMarkupColorAttribute, @selector(setColor:)),
        GSAttr(@"bordered", GSMarkupBoolAttribute,  @selector(setBordered:))
    ]);
}

@end


#pragma mark - Segmented control

/*
 * A segmented control that can take its segments from an itemsBinding
 * (labels from the bound key, tags from the "valueFace" option) and that
 * posts KVO notifications for selectedSegment.
 */
@implementation FSObservableSegmentedControl : CPSegmentedControl

- (void)setSegments:(CPArray)anArray
{
    var info = [CPBinder infoForBinding:@"segments" forObject:self],
        labels = anArray || [],
        tags = nil;

    if (info)
    {
        var options = [info objectForKey:CPOptionsKey],
            controller = [info objectForKey:CPObservedObjectKey],
            keyPath = [info objectForKey:CPObservedKeyPathKey],
            labelKey = keyPath.substring(keyPath.lastIndexOf(".") + 1),
            valueKey = [options objectForKey:@"valueFace"],
            source = [controller arrangedObjects];

        if (valueKey)
            valueKey = valueKey.substring(valueKey.lastIndexOf(".") + 1);

        labels = [];
        tags = valueKey ? [] : nil;

        for (var i = 0, count = [source count]; i < count; i++)
        {
            var object = [source objectAtIndex:i];

            labels.push([object valueForKey:labelKey]);

            if (tags)
                tags.push([object valueForKey:valueKey]);
        }
    }

    [self setSegmentCount:labels.length];

    for (var i = 0; i < labels.length; i++)
    {
        [self setLabel:labels[i] forSegment:i];

        if (tags)
            [self setTag:tags[i] forSegment:i];
    }

    if (labels.length)
        [self setSelectedSegment:0];
}

- (void)setSelected:(BOOL)isSelected forSegment:(unsigned)aSegment
{
    [self willChangeValueForKey:@"selectedSegment"];
    [super setSelected:isSelected forSegment:aSegment];
    [self didChangeValueForKey:@"selectedSegment"];
}

@end


/*
 * <segmentedControl trackingMode="selectOne|selectAny|momentary">
 *     <segmentedControlItem title="Day" tag="1" width="60" image="..."
 *                           selected="yes" enabled="yes" toolTip="..."/>
 * </segmentedControl>
 */
@implementation GSMarkupTagSegmentedControl : GSMarkupTagControl

+ (CPString)tagName
{
    return @"segmentedControl";
}

+ (Class)platformObjectClass
{
    return [FSObservableSegmentedControl class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"trackingMode", GSMarkupEnumAttribute, @selector(setTrackingMode:), {
            "selectOne": GSConstant("CPSegmentSwitchTrackingSelectOne"),
            "selectAny": GSConstant("CPSegmentSwitchTrackingSelectAny"),
            "momentary": GSConstant("CPSegmentSwitchTrackingMomentary") })
    ]);
}

- (id)initPlatformObject:(id)aControl
{
    [self setDefaultValue:@"25" forAttribute:@"height"];

    aControl = [super initPlatformObject:aControl];

    var items = [self tagContent];

    [aControl setSegmentCount:items.length];

    for (var i = 0; i < items.length; i++)
    {
        var item = items[i],
            width = [item floatValueForAttribute:@"width"],
            image = [item imageValueForAttribute:@"image"],
            enabled = [item boolValueForAttribute:@"enabled"];

        [aControl setLabel:[item localizedStringValueForAttribute:@"title"] || @"" forSegment:i];
        [aControl setTag:[item intValueForAttribute:@"tag"] forSegment:i];

        if (width > 0)
            [aControl setWidth:width forSegment:i];

        if (image)
            [aControl setImage:image forSegment:i];

        if (enabled === 0)
            [aControl setEnabled:NO forSegment:i];

        if ([item boolValueForAttribute:@"selected"] === 1)
            [aControl setSelected:YES forSegment:i];
    }

    return aControl;
}

@end


@implementation GSMarkupTagSegmentedControlItem : GSMarkupTagObject

+ (CPString)tagName
{
    return @"segmentedControlItem";
}

+ (CPArray)localizableAttributes
{
    return [@"title"];
}

@end


#pragma mark - Web view

/*
 * <webView mainFrameURL="https://example.com" scrollMode="auto|appKit|native"
 *          drawsBackground="no">optional HTML content</webView>
 */
@implementation GSMarkupTagWebView : GSMarkupTagView

+ (CPString)tagName
{
    return @"webView";
}

+ (Class)platformObjectClass
{
    return [CPWebView class];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"drawsBackground",  GSMarkupBoolAttribute,      @selector(setDrawsBackground:)),
        GSAttr(@"scrollMode",       GSMarkupEnumAttribute,      @selector(setScrollMode:), {
            "auto": GSConstant("CPWebViewScrollAuto"), "appKit": GSConstant("CPWebViewScrollAppKit"),
            "native": GSConstant("CPWebViewScrollNative"), "none": GSConstant("CPWebViewScrollNone") }),
        GSAttr(@"mainFrameURL",     GSMarkupStringAttribute,    @selector(setMainFrameURL:))
    ]);
}

- (id)initPlatformObject:(id)aWebView
{
    aWebView = [super initPlatformObject:aWebView];

    var html = [self textContent];

    if (html)
        [aWebView loadHTMLString:html];

    return aWebView;
}

@end
