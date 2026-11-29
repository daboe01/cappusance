/* -*-objc-*-
   GSMarkupTagMenu.j - <menu>

   Author: Nicola Pero <n.pero@mi.flashnet.it>

   This file is part of GNUstep Renaissance; LGPL v2 or later.
*/

/*
 * <menu type="main">
 *     <menu title="File">
 *         <menuItem title="Open" action="open:" keyEquivalent="o"/>
 *         <menuSeparator/>
 *     </menu>
 * </menu>
 *
 * type: main (becomes the application's main menu), windows, services,
 * font.  autoenablesItems="no" disables automatic validation.  A nested
 * <menu> becomes a submenu.
 */

@import "GSMarkupTagMenuItem.j"

@implementation GSMarkupTagMenu : GSMarkupTagObject

+ (CPString)tagName
{
    return @"menu";
}

+ (CPArray)localizableAttributes
{
    return [@"title"];
}

+ (CPArray)attributeSpecs
{
    return [super attributeSpecs].concat([
        GSAttr(@"autoenablesItems", GSMarkupBoolAttribute,  @selector(setAutoenablesItems:)),
        GSAttr(@"minimumWidth",     GSMarkupFloatAttribute, @selector(setMinimumWidth:)),
        GSAttr(@"showsStateColumn", GSMarkupBoolAttribute,  @selector(setShowsStateColumn:)),
        GSAttr(@"font",             GSMarkupFontAttribute,  @selector(setFont:))
    ]);
}

- (CPString)_type
{
    return [_attributes objectForKey:@"type"];
}

- (id)allocPlatformObject
{
    if ([self _type] === @"font")
    {
        var fontManager = [CPFontManager sharedFontManager];

        if ([fontManager respondsToSelector:@selector(fontMenu:)])
            return [fontManager fontMenu:YES];
    }

    return [CPMenu alloc];
}

- (id)initPlatformObject:(id)aPlatformObject
{
    var title = [self localizedStringValueForAttribute:@"title"];

    /* The font menu comes initialised.  */
    if ([self _type] === @"font" && [aPlatformObject respondsToSelector:@selector(itemArray)])
    {
        if (title)
            [aPlatformObject setTitle:title];

        return aPlatformObject;
    }

    return title ? [aPlatformObject initWithTitle:title] : [aPlatformObject init];
}

- (id)postInitPlatformObject:(id)aMenu
{
    var content = [self tagContent];

    for (var i = 0; i < content.length; i++)
    {
        var item = [content[i] platformObject];

        if ([item isKindOfClass:[CPMenu class]])
        {
            var submenuItem = [[CPMenuItem alloc] initWithTitle:[item title] action:nil keyEquivalent:@""];

            [aMenu addItem:submenuItem];
            [aMenu setSubmenu:item forItem:submenuItem];
        }
        else if ([item isKindOfClass:[CPMenuItem class]])
            [aMenu addItem:item];
    }

    switch ([self _type])
    {
        case @"main":
            [CPApp setMainMenu:aMenu];
            [CPMenu setMenuBarVisible:YES];
            break;

        case @"windows":
            GSPerformIfResponds(CPApp, @selector(setWindowsMenu:), aMenu);
            break;

        case @"services":
            GSPerformIfResponds(CPApp, @selector(setServicesMenu:), aMenu);
            break;
    }

    return aMenu;
}

@end
