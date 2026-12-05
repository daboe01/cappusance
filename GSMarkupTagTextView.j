/* -*-objc-*-
   GSMarkupTagTextView.j - <textView>

   Author: Nicola Pero <n.pero@mi.flashnet.it>
   Author of Cappuccino port: Daniel Boehringer (2012)

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * <scrollView hasHorizontalScroller="no">
 *     <textView editable="yes" richText="no" font="Courier 12"
 *               textColor="black" backgroundColor="white"
 *               textAlignment="left" textContainerInset="4 4">initial text</textView>
 * </scrollView>
 *
 * A text view should always be enclosed in a scroll view, which sets up its
 * resizing behaviour.
 */

@import <AppKit/CPTextView.j>
@import "GSMarkupTagControl.j"

@implementation GSMarkupTagTextView : GSMarkupTagView

+ (CPString)tagName
{
    return @"textView";
}

+ (Class)platformObjectClass
{
    return [CPTextView class];
}

+ (CPArray)attributeSpecs
{
    GSControlValueTables();

    return [super attributeSpecs].concat([
        GSAttr(@"editable",             GSMarkupBoolAttribute,      @selector(setEditable:)),
        GSAttr(@"selectable",           GSMarkupBoolAttribute,      @selector(setSelectable:)),
        GSAttr(@"enabled",              GSMarkupBoolAttribute,      @selector(setEnabled:)),
        GSAttr(@"richText",             GSMarkupBoolAttribute,      @selector(setRichText:)),
        GSAttr(@"usesFontPanel",        GSMarkupBoolAttribute,      @selector(setUsesFontPanel:)),
        GSAttr(@"allowsUndo",           GSMarkupBoolAttribute,      @selector(setAllowsUndo:)),
        GSAttr(@"usesRuler",            GSMarkupBoolAttribute,      @selector(setUsesRuler:)),
        GSAttr(@"importsGraphics",      GSMarkupBoolAttribute,      @selector(setImportsGraphics:)),
        GSAttr(@"importGraphics",       GSMarkupBoolAttribute,      @selector(setImportsGraphics:)),
        GSAttr(@"font",                 GSMarkupFontAttribute,      @selector(setFont:)),
        GSAttr(@"textColor",            GSMarkupColorAttribute,     @selector(setTextColor:)),
        GSAttr(@"insertionPointColor",  GSMarkupColorAttribute,     @selector(setInsertionPointColor:)),
        GSAttr(@"textAlignment",        GSMarkupEnumAttribute,      @selector(setAlignment:), GSTextAlignmentValues),
        GSAttr(@"textContainerInset",   GSMarkupSizeAttribute,      @selector(setTextContainerInset:))
    ]);
}

- (id)initPlatformObject:(id)aPlatformObject
{
    aPlatformObject = [super initPlatformObject:aPlatformObject];

    var text = [self textContent];

    if (text)
        [aPlatformObject setString:text];

    return aPlatformObject;
}

@end
