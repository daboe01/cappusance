/* -*-objc-*-
   GSMarkupTagButton.j - <button>, <checkBox>, <switchButton>, <radio>

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * <button title="OK" action="ok:" target="#CPOwner" keyEquivalent="\r"
 *         type="momentaryPushIn|momentaryChange|pushOnPushOff|toggle|switch|radio|onOff"
 *         bezelStyle="rounded|regularSquare|texturedRounded|roundRect|recessed|inline|hud|..."
 *         image="add.png" imagePosition="left|right|above|below|overlaps|imageOnly"
 *         alternateTitle="..." alternateImage="..." state="on|off|mixed"/>
 *
 * <checkBox title="..." state="on" allowsMixedState="yes"/>
 * <radio title="A" group="choice" state="on"/>  radios with the same group
 *                                               name in one file are exclusive
 */

@import "GSMarkupTagControl.j"

function GSStateValues()
{
    return { "on": CPOnState, "off": CPOffState, "mixed": CPMixedState };
}

function GSImagePositionValues()
{
    return { "noImage": CPNoImage, "imageOnly": CPImageOnly, "left": CPImageLeft, "right": CPImageRight,
             "below": CPImageBelow, "above": CPImageAbove, "overlaps": CPImageOverlaps };
}

function GSKeyModifierValues()
{
    return { "noKey": 0, "controlKey": CPControlKeyMask, "alternateKey": CPAlternateKeyMask,
             "commandKey": CPCommandKeyMask, "shiftKey": CPShiftKeyMask };
}


@implementation GSMarkupTagButton : GSMarkupTagControl

+ (CPString)tagName
{
    return @"button";
}

+ (Class)platformObjectClass
{
    return [CPButton class];
}

+ (CPArray)localizableAttributes
{
    return [@"title", @"alternateTitle", @"toolTip"];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"alternateTitle",               GSMarkupLocalizedAttribute, @selector(setAlternateTitle:)),
        GSAttr(@"image",                        GSMarkupImageAttribute,     @selector(setImage:)),
        GSAttr(@"alternateImage",               GSMarkupImageAttribute,     @selector(setAlternateImage:)),
        GSAttr(@"imagePosition",                GSMarkupEnumAttribute,      @selector(setImagePosition:), GSImagePositionValues()),
        GSAttr(@"keyEquivalent",                GSMarkupStringAttribute,    @selector(setKeyEquivalent:)),
        GSAttr(@"keyEquivalentModifierMask",    GSMarkupMaskAttribute,      @selector(setKeyEquivalentModifierMask:), GSKeyModifierValues()),
        GSAttr(@"bordered",                     GSMarkupBoolAttribute,      @selector(setBordered:)),
        GSAttr(@"allowsMixedState",             GSMarkupBoolAttribute,      @selector(setAllowsMixedState:)),
        GSAttr(@"state",                        GSMarkupEnumAttribute,      @selector(setState:), GSStateValues()),
        GSAttr(@"imageDimsWhenDisabled",        GSMarkupBoolAttribute,      @selector(setImageDimsWhenDisabled:))
    ]);
}

+ (Object)buttonTypeValues
{
    return {
        "momentaryLight": GSConstant("CPMomentaryLightButton"),
        "momentaryPushIn": GSConstant("CPMomentaryPushInButton"),
        "momentaryChange": GSConstant("CPMomentaryChangeButton"),
        "pushOnPushOff": GSConstant("CPPushOnPushOffButton"),
        "onOff": GSConstant("CPOnOffButton"),
        "toggle": GSConstant("CPToggleButton"),
        "switch": GSConstant("CPSwitchButton"),
        "radio": GSConstant("CPRadioButton")
    };
}

+ (Object)bezelStyleValues
{
    return {
        "rounded": GSConstant("CPRoundedBezelStyle"),
        "regularSquare": GSConstant("CPRegularSquareBezelStyle"),
        "thickSquare": GSConstant("CPThickSquareBezelStyle"),
        "thickerSquare": GSConstant("CPThickerSquareBezelStyle"),
        "disclosure": GSConstant("CPDisclosureBezelStyle"),
        "shadowlessSquare": GSConstant("CPShadowlessSquareBezelStyle"),
        "circular": GSConstant("CPCircularBezelStyle"),
        "texturedSquare": GSConstant("CPTexturedSquareBezelStyle"),
        "helpButton": GSConstant("CPHelpButtonBezelStyle"),
        "smallSquare": GSConstant("CPSmallSquareBezelStyle"),
        "texturedRounded": GSConstant("CPTexturedRoundedBezelStyle"),
        "roundRect": GSConstant("CPRoundRectBezelStyle"),
        "recessed": GSConstant("CPRecessedBezelStyle"),
        "roundedDisclosure": GSConstant("CPRoundedDisclosureBezelStyle"),
        "hud": GSConstant("CPHUDBezelStyle"),
        "inline": GSConstant("CPInlineBezelStyle")
    };
}

- (BOOL)_isSwitchOrRadio
{
    var type = [_attributes objectForKey:@"type"];
    return type === @"switch" || type === @"radio";
}

- (id)initPlatformObject:(id)aPlatformObject
{
    aPlatformObject = [super initPlatformObject:aPlatformObject];

    [aPlatformObject setTitle:[self localizedStringValueForAttribute:@"title"] || @""];

    /* Obsolete attribute "key".  */
    if ([_attributes objectForKey:@"keyEquivalent"] === nil && [_attributes objectForKey:@"key"] !== nil)
    {
        CPLog.warn("The 'key' attribute of <button> is obsolete; use 'keyEquivalent'");
        [_attributes setObject:[_attributes objectForKey:@"key"] forKey:@"keyEquivalent"];
    }

    var buttonType = [self enumValueForAttribute:@"type" values:[[self class] buttonTypeValues]];

    if ([_attributes objectForKey:@"type"] === nil)
        buttonType = GSConstant("CPMomentaryPushInButton");

    if (buttonType !== nil && buttonType !== undefined && [aPlatformObject respondsToSelector:@selector(setButtonType:)])
        [aPlatformObject setButtonType:buttonType];

    var sound = [_attributes objectForKey:@"sound"],
        soundClass = CPClassFromString(@"CPSound");

    if (sound && soundClass && [aPlatformObject respondsToSelector:@selector(setSound:)])
        [aPlatformObject setSound:[soundClass soundNamed:sound]];

    return aPlatformObject;
}

- (id)postInitPlatformObject:(id)aPlatformObject
{
    var bezelStyle = [self enumValueForAttribute:@"bezelStyle" values:[[self class] bezelStyleValues]];

    if ((bezelStyle === nil || bezelStyle === undefined) && ![self _isSwitchOrRadio])
        bezelStyle = CPRoundedBezelStyle;

    if (bezelStyle !== nil && bezelStyle !== undefined)
        [aPlatformObject setBezelStyle:bezelStyle];

    [aPlatformObject sizeToFit];

    return [super postInitPlatformObject:aPlatformObject];
}

@end


@implementation GSMarkupTagCheckBox : GSMarkupTagControl

+ (CPString)tagName
{
    return @"checkBox";
}

+ (Class)platformObjectClass
{
    return [CPCheckBox class];
}

+ (CPArray)localizableAttributes
{
    return [@"title", @"toolTip"];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"title",            GSMarkupLocalizedAttribute, @selector(setTitle:)),
        GSAttr(@"allowsMixedState", GSMarkupBoolAttribute,      @selector(setAllowsMixedState:)),
        GSAttr(@"state",            GSMarkupEnumAttribute,      @selector(setState:), GSStateValues()),
        GSAttr(@"image",            GSMarkupImageAttribute,     @selector(setImage:))
    ]);
}

- (id)initPlatformObject:(id)aPlatformObject
{
    aPlatformObject = [super initPlatformObject:aPlatformObject];

    [aPlatformObject setTitle:@""];
    [aPlatformObject setHighlightsBy:CPContentsCellMask];
    [aPlatformObject setShowsStateBy:CPContentsCellMask];

    return aPlatformObject;
}

@end


/* Legacy: a check box with selected="yes".  */
@implementation GSMarkupTagSwitchButton : GSMarkupTagCheckBox

+ (CPString)tagName
{
    return @"switchButton";
}

- (id)initPlatformObject:(id)aPlatformObject
{
    aPlatformObject = [super initPlatformObject:aPlatformObject];

    if ([self boolValueForAttribute:@"selected"] === 1)
        [aPlatformObject setState:CPOnState];

    return aPlatformObject;
}

@end


@implementation GSMarkupTagRadio : GSMarkupTagCheckBox

+ (CPString)tagName
{
    return @"radio";
}

+ (Class)platformObjectClass
{
    return [CPRadio class];
}

- (id)initPlatformObject:(id)aPlatformObject
{
    var groupName = [_attributes objectForKey:@"group"],
        group = nil;

    if (groupName)
    {
        /* Groups are scoped to the markup file being loaded.  */
        var decoder = [CPBundle respondsToSelector:@selector(sharedGSMarkupDecoder)] ? [CPBundle sharedGSMarkupDecoder] : nil,
            scope = decoder || GSMarkupTagRadio;

        if (!scope._gsRadioGroups)
            scope._gsRadioGroups = {};

        group = scope._gsRadioGroups[groupName];

        if (!group)
            group = scope._gsRadioGroups[groupName] = [[CPRadioGroup alloc] init];
    }

    aPlatformObject = group ? [aPlatformObject initWithFrame:[self _initialFrame] radioGroup:group]
                            : [aPlatformObject initWithFrame:[self _initialFrame]];

    [aPlatformObject setTitle:@""];

    return aPlatformObject;
}

@end
