/* -*-objc-*-
   GSMarkupTagControl.j - <control>, base of all control tags

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * Attributes: action, continuous, enabled, sendActionOn, textAlignment
 * (left|right|center|justified|natural), verticalAlignment
 * (top|center|bottom), font, textColor, controlSize (mini|small|regular),
 * lineBreakMode (wordWrap|charWrap|clip|truncateHead|truncateTail|
 * truncateMiddle), stringValue, intValue, doubleValue.
 * The target is an outlet: target="#controller".
 */

@import "GSMarkupTagView.j"

var GSTextAlignmentValues = nil,
    GSVerticalTextAlignmentValues = nil,
    GSControlSizeValues = nil,
    GSLineBreakModeValues = nil,
    GSEventMaskValues = nil;

function GSControlValueTables()
{
    if (GSTextAlignmentValues)
        return;

    GSTextAlignmentValues = {
        "left": CPLeftTextAlignment, "right": CPRightTextAlignment, "center": CPCenterTextAlignment,
        "justified": CPJustifiedTextAlignment, "natural": CPNaturalTextAlignment
    };

    GSVerticalTextAlignmentValues = {
        "top": CPTopVerticalTextAlignment, "center": CPCenterVerticalTextAlignment, "bottom": CPBottomVerticalTextAlignment
    };

    GSControlSizeValues = {
        "mini": CPMiniControlSize, "small": CPSmallControlSize, "regular": CPRegularControlSize
    };

    GSLineBreakModeValues = {
        "wordWrap": CPLineBreakByWordWrapping, "charWrap": CPLineBreakByCharWrapping,
        "clip": CPLineBreakByClipping, "truncateHead": CPLineBreakByTruncatingHead,
        "truncateTail": CPLineBreakByTruncatingTail, "truncateMiddle": CPLineBreakByTruncatingMiddle
    };

    /* Only masks that exist in this Cappuccino version.  */
    var candidates = {
        "leftMouseDown": "CPLeftMouseDownMask", "leftMouseUp": "CPLeftMouseUpMask",
        "rightMouseDown": "CPRightMouseDownMask", "rightMouseUp": "CPRightMouseUpMask",
        "otherMouseDown": "CPOtherMouseDownMask", "otherMouseUp": "CPOtherMouseUpMask",
        "mouseMoved": "CPMouseMovedMask", "leftMouseDragged": "CPLeftMouseDraggedMask",
        "rightMouseDragged": "CPRightMouseDraggedMask", "otherMouseDragged": "CPOtherMouseDraggedMask",
        "mouseEntered": "CPMouseEnteredMask", "mouseExited": "CPMouseExitedMask",
        "keyDown": "CPKeyDownMask", "keyUp": "CPKeyUpMask", "flagsChanged": "CPFlagsChangedMask",
        "appKitDefined": "CPAppKitDefinedMask", "appKeyDefined": "CPAppKitDefinedMask",
        "systemDefined": "CPSystemDefinedMask", "applicationDefined": "CPApplicationDefinedMask",
        "periodic": "CPPeriodicMask", "cursorUpdate": "CPCursorUpdateMask",
        "scrollWheel": "CPScrollWheelMask", "anyEvent": "CPAnyEventMask"
    };

    GSEventMaskValues = {};

    var globalObject = (typeof window !== "undefined") ? window : global;

    for (var name in candidates)
        if (candidates.hasOwnProperty(name) && globalObject[candidates[name]] !== undefined)
            GSEventMaskValues[name] = globalObject[candidates[name]];
}


@implementation GSMarkupTagControl : GSMarkupTagView

+ (CPString)tagName
{
    return @"control";
}

+ (Class)platformObjectClass
{
    return [CPControl class];
}

+ (CPArray)attributeSpecs
{
    GSControlValueTables();

    return [super attributeSpecs].concat([
        GSAttr(@"action",               GSMarkupSelectorAttribute,  @selector(setAction:)),
        GSAttr(@"continuous",           GSMarkupBoolAttribute,      @selector(setContinuous:)),
        GSAttr(@"enabled",              GSMarkupBoolAttribute,      @selector(setEnabled:)),
        GSAttr(@"sendActionOn",         GSMarkupMaskAttribute,      @selector(sendActionOn:),           GSEventMaskValues),
        GSAttr(@"align",                GSMarkupEnumAttribute,      @selector(setAlignment:),           GSTextAlignmentValues),
        GSAttr(@"textAlignment",        GSMarkupEnumAttribute,      @selector(setAlignment:),           GSTextAlignmentValues),
        GSAttr(@"verticalAlignment",    GSMarkupEnumAttribute,      @selector(setVerticalAlignment:),   GSVerticalTextAlignmentValues),
        GSAttr(@"controlSize",          GSMarkupEnumAttribute,      @selector(setControlSize:),         GSControlSizeValues),
        GSAttr(@"lineBreakMode",        GSMarkupEnumAttribute,      @selector(setLineBreakMode:),       GSLineBreakModeValues),
        GSAttr(@"font",                 GSMarkupFontAttribute,      @selector(setFont:)),
        GSAttr(@"textColor",            GSMarkupColorAttribute,     @selector(setTextColor:)),
        GSAttr(@"intValue",             GSMarkupIntAttribute,       @selector(setIntValue:)),
        GSAttr(@"doubleValue",          GSMarkupFloatAttribute,     @selector(setDoubleValue:))
    ]);
}

@end
