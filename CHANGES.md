# Cappusance – rework notes

Markup written for the previous version keeps working; the exceptions are
listed under "Behaviour changes".  All files were syntax-checked with the
Objective-J compiler (objj-transpiler).

## Behaviour changes (please check your markup)

* **`valign="top"` / `valign="bottom"` were swapped.**  They came from
  GNUstep's unflipped coordinates; in Cappuccino `top` now really means top.
  If you used `top` to get bottom alignment, switch to `bottom` (or `max`).
* `<label width="...">` is no longer overridden by `sizeToFit`.
* Hex colours written with `#` (`textColor="#333"`) now work.  Previously
  they were silently turned into (broken) outlets.
* Localization is active again (`title`, `toolTip`, `placeholder`, label
  text ...).  Strings without a translation are unchanged.  The global
  `CPBundle -localizedStringForKey:value:table:` override was removed.
* Numeric Fireside columns are parsed with `parseFloat` (decimals were
  truncated before) and return `nil` instead of `NaN` for empty values.
* `[fsObject setValue:nil forKey:col]` now stores NULL instead of being
  ignored.
* `-[FSObject reload]` refreshes the object in place instead of creating a
  second instance (keeps selections and live sync intact).
* Writes are serialized (one request at a time) and updates made while an
  INSERT is in flight are sent after the server answered with the new key.
* Split view autosave is re-enabled after the user moves a divider (it was
  disabled permanently after the first restore).
* `<datePicker>` gets a `locale` attribute; the default stays `de_DE`
  (`locale="current"` follows the browser).
* Auto-generated ids are now `__gs_<tag><n>` (they were all `<tag>NaN`).

## Bugs fixed

Fireside / FSMutableArray
* INSERT answer cleared pending values without moving them to the object.
* UPDATE answers like `{"status":"ok"}` were merged into the object.
* Changes made while a request was running were lost.
* `indexOfObject:inRange:` used the range length as end index.
* `removeObject:inRange:` referenced an undefined variable and deleted rows twice.
* `firstObject`, `lastObject`, `removeAllObjects`, enumerators etc. read
  the (always empty) underlying JS array.
* `requestForAddressingAllObjectsInEntity:` was missing (crash with
  `autoFetch="yes"` and `fullyReloadAsync`).
* `relationshipsWithTargetEntity:` crashed before the first relationship existed.
* Relative base URLs produced invalid WebSocket URLs; reconnects now back off.
* HTTP errors are detected and posted as `FSStoreRequestDidFailNotification`.
* Pending changes `""`/`0` were ignored by `valueForKey:`.

Autolayout
* `min()` (undefined in JavaScript) crashed with several forced lengths.
* Segment layouts were aliased (JS objects are not copied like C structs).
* Removing line part information did not trigger a relayout.
* Removing a view attached the proportions of later views to the wrong view.
* Switching the box type with views present lost them.
* Debug drawing used non-existent APIs.

Markup
* Awaker and localizer used undeclared ivars (shared globals across loads).
* `tagMapping` was applied after parsing (no effect).
* Objects built during parsing were neither awoken nor localized.
* `-entities` returned an undefined ivar; `emptyIsValid` read the wrong attribute.
* `autoFetch` ignored replicated entities (`entity@2`).
* Text content of `<textField>` was set as an array.
* Button bezel style was always overwritten; switches got a push bezel.
* `<stepper>` inherited level indicator setters it does not have.
* Segment widths used the control's width.
* `itemsPredicate` / `filterKeyPath` called undefined methods.
* `zebra="yes"` never worked.
* Tab in tables passed a column index instead of the column to the delegate.
* Column undo crashed with plain `CPArrayController`s; multiple bindings
  transformed the value cumulatively.
* `texturedBackground` cleared the window style.
* Two classes claimed `<comboBox>`; `<secureField>` and `<progressIndicator>`
  never resolved.
* Stray `debugger` statement in `<buttonBar>`; leaked global `peek` in `<tokenField>`.
* XML parse errors were ignored.

## Architecture

* `GSAutoLayoutBox` implements both boxes (they were 700-line mirror
  copies); `GSAutoLayoutHBox`/`VBox` are thin subclasses.  Same for the
  `<hbox>`/`<vbox>` tags (`GSMarkupTagAutoLayoutBox`).
* Declarative attributes: tags list `GSAttr(name, type, setter)` specs in
  `+attributeSpecs`; setters are only called if the object implements them.
* One parser each for colours, fonts, images, enums and masks
  (`GSMarkupTagObjectAdditions.j`).
* Binding post-processing lives in `GSMarkupDecoderBindings.j`; any
  `<name>Binding` attribute works.
* The CPSplitView monkey patch is isolated in `CPSplitView+GSAutosaveFix.j`.
* `GSMarkupTagCappuccinoAdditions.j` is split by topic and now only imports
  the topic files.
* Legacy globals (`CPZeroRect`, `CPEqualRects`) moved to `GSRenaissanceCompat.j`.

## New tags

`panel`, `space`, `radio`, `colorWell`, `stackView`, `visualEffectView`,
`popover`, `toolbar` (+ items), `outlineView`, `browser`, `ruleEditor`,
`predicateEditor` (+ row templates), `objectController`, `treeController`,
`dictionaryController`, `userDefaultsController`, `viewController`,
`windowController`, `numberFormatter`, `dateFormatter`, `comboBoxItem`,
`progressIndicator` (correct spelling; `progresIndicator` still works).

## New attributes (selection)

* views: `backgroundColor`, `alphaValue`, `tag`, `clipsToBounds`, generic `<name>Binding`
* controls: `textColor`, `verticalAlignment`, `controlSize`, `lineBreakMode`, `justified`/`natural` alignment
* `box`: `titlePosition`, `borderType`, `boxType`, `fillColor`, `borderColor`, `borderWidth`, `cornerRadius`, `contentViewMargins`
* `button`: `bezelStyle`, `bordered`, `state`, `allowsMixedState`, `type="radio|onOff"`
* `image`: `image="icon:..."`, `scaling="upOrDown|down"`, `hasShadow`
* `scrollView`: `autohidesScrollers`, `scrollerStyle`, `scrollerKnobStyle`
* `slider`: tick marks, `sliderType`, `trackFillColor`
* `splitView`: `dividerStyle`
* `tableView`: `gridStyleMask`, `intercellSpacing`, `selectionHighlightStyle`, `columnAutoresizingStyle`, `headerHidden`
* `tableColumn`: `keyPath`, `hidden`, `headerAlignment`, `headerToolTip`, `sortKey`, `dataViewClass`
* `tabView`: all tab types, `selectedIndex`, `font`; `tabViewItem image`
* `textView`: `font`, `textColor`, `textAlignment`, `textContainerInset`
* `searchField`: `maximumRecents`, `sendsWholeSearchString` ...
* `menuItem`: `hidden`, `toolTip`, `indentationLevel`, `alternate`, `representedObject`
* `window`: `utility`, `fullSizeContentView`, `level`, `hasShadow`, `movableByWindowBackground`, working `autosaveName`
* `arrayController`: `avoidsEmptySelection`, `preservesSelection`, `selectsInsertedObjects`, `clearsFilterPredicateOnInsertion`
* `binding` connector: `binding`, `continuous`, `nullPlaceholder`, `valueTransformer`
* `relationship type="fuzzy"`
* `CPBundle +loadResourceNamed:owner:completionHandler:` (asynchronous), `+loadGSMarkupNamed:owner:`
* `FSStore -initWithBaseURL:liveSync:`, `-setLiveSyncEnabled:`, `-entityNamed:`
