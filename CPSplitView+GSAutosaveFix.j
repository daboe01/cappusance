/*
 * CPSplitView+GSAutosaveFix.j
 *
 * Monkey patch of CPSplitView's autosave and subview adjustment.  It relies
 * on private ivars (_arrangedSubviews, _isFlexible, _ratios,
 * _shouldRestoreFromAutosaveUnlessFrameSize ...) of the Cappuccino version
 * it was written for and may need updating with Cappuccino.
 *
 * Behaviour (unchanged from previous versions):
 *  - while _shouldRestoreFromAutosaveUnlessFrameSize is set, frame changes
 *    do not overwrite the saved positions;
 *  - restored frames keep the split view's current size in the other
 *    direction;
 *  - -adjustSubviews distributes space by the stored ratios and only posts
 *    the resize notifications once.
 *
 * Note: as -setFrameSize: here calls CPView's implementation directly,
 * Cappuccino's own reset of _shouldRestoreFromAutosaveUnlessFrameSize does
 * not happen.  GSMarkupTagSplitView therefore clears the flag itself once
 * the user moves a divider (see -splitViewDidResizeSubviews: handling in
 * GSMarkupTagSplitView.j).
 */

@import <AppKit/CPSplitView.j>

var GSShouldSuppressResizeNotifications = 1,
    GSDidPostWillResizeNotification     = 2,
    GSDidSuppressResizeNotification     = 4;

@implementation CPSplitView (GSAutosaveFix)

- (void)setFrameSize:(CGSize)aSize
{
    var restoring = !!self._shouldRestoreFromAutosaveUnlessFrameSize;

    if (restoring)
        self._shouldAutosave = NO;

    [super setFrameSize:aSize];

    if (restoring)
        self._shouldAutosave = YES;
}

- (void)_autosave
{
    if (self._shouldRestoreFromAutosaveUnlessFrameSize || !self._shouldAutosave || !self._autosaveName)
        return;

    var userDefaults = [CPUserDefaults standardUserDefaults],
        framesKey = [self _framesKeyForAutosaveName:[self autosaveName]],
        precollapseKey = [self _precollapseKeyForAutosaveName:[self autosaveName]],
        subviews = self._arrangedSubviews,
        positions = [],
        preCollapse = [];

    for (var i = 0; i < subviews.length; i++)
    {
        positions.push(CGStringFromRect([subviews[i] frame]));
        preCollapse.push([self._preCollapsePositions objectForKey:"" + i]);
    }

    [userDefaults setObject:positions forKey:framesKey];
    [userDefaults setObject:preCollapse forKey:precollapseKey];
}

- (void)_restoreFromAutosave
{
    if (!self._autosaveName)
        return;

    var userDefaults = [CPUserDefaults standardUserDefaults],
        frames = [userDefaults objectForKey:[self _framesKeyForAutosaveName:[self autosaveName]]],
        preCollapse = [userDefaults objectForKey:[self _precollapseKeyForAutosaveName:[self autosaveName]]],
        otherComponent = self._otherSizeComponent;

    if (frames)
    {
        var otherSize = [self frame].size[otherComponent],
            subviews = self._arrangedSubviews,
            dividers = self._dividerSubviews;

        self._shouldAutosave = NO;

        for (var i = 0; i < subviews.length && i < frames.length; i++)
        {
            var frame = CGRectFromString(frames[i]);
            frame.size[otherComponent] = otherSize;
            [subviews[i] setFrame:frame];
        }

        for (var i = 0; i < dividers.length; i++)
        {
            var size = CGSizeMakeCopy([dividers[i] frameSize]);
            size[otherComponent] = otherSize;
            [dividers[i] setFrameSize:size];
        }

        self._shouldAutosave = YES;
    }

    if (preCollapse)
    {
        self._preCollapsePositions = [CPMutableDictionary dictionary];

        for (var i = 0; i < preCollapse.length; i++)
            if (preCollapse[i] !== nil)
                [self._preCollapsePositions setObject:preCollapse[i] forKey:String(i)];
    }
}

- (void)adjustSubviews
{
    if ((self._suppressResizeNotificationsMask & GSDidPostWillResizeNotification) === 0)
    {
        [self _postNotificationWillResize];
        self._suppressResizeNotificationsMask |= GSDidPostWillResizeNotification;
    }

    var subviews = self._arrangedSubviews,
        isFlexible = self._isFlexible,
        ratios = self._ratios,
        sizeComponent = self._sizeComponent,
        count = subviews.length,
        sizeToFit = [self frame].size[sizeComponent] - self._dividerSubviews.length * [self dividerThickness],
        fixedSize = 0;

    for (var i = 0; i < count; i++)
        if (!isFlexible[i])
            fixedSize += [subviews[i] frameSize][sizeComponent];

    /* Distribute available space by ratio; rounding errors are carried
     * forward so that the sizes add up exactly.  */
    var distribute = function(available, onFlexible)
    {
        var remaining = available,
            participants = 0,
            cumulativeFloat = 0.0,
            cumulativeInt = 0;

        for (var i = 0; i < count; i++)
        {
            var size = CGSizeMakeCopy([subviews[i] frameSize]);

            if (!!isFlexible[i] === onFlexible)
            {
                participants++;

                var floatSize = MIN(available * ratios[i], remaining);
                cumulativeFloat += floatSize;

                var intSize = ROUND(cumulativeFloat) - cumulativeInt;
                cumulativeInt += intSize;
                remaining -= size[sizeComponent] = intSize;
            }
            else if (!onFlexible)
                size[sizeComponent] = 0;
            else
                continue;

            [subviews[i] setFrameSize:size];
        }

        if (remaining > 0)
            [self _distribute:remaining amoung:participants onFlexible:onFlexible fromIndex:0 toIndex:count - 1];
    };

    if (fixedSize < sizeToFit)
        distribute(sizeToFit - fixedSize, YES);
    else
        distribute(sizeToFit, NO);

    if ((self._suppressResizeNotificationsMask & GSShouldSuppressResizeNotifications) !== 0)
        self._suppressResizeNotificationsMask |= GSDidSuppressResizeNotification;
    else
        [self _postNotificationDidResize];

    [self layoutSubviews];
}

@end
