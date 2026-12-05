/* -*-objc-*-
   GSMarkupTagCappuccinoAdditions.j

   Tags for Cappuccino controls that have no GNUstep Renaissance
   counterpart.  They used to live in this file; they are now split by
   topic and this file imports them all, so existing @imports keep working.

   Author: Daniel Boehringer (2012)

   This library is free software; you can redistribute it and/or
   modify it under the terms of the GNU Library General Public
   License as published by the Free Software Foundation; either
   version 2 of the License, or (at your option) any later version.
*/

@import "GSMarkupTagButton.j"           // checkBox, switchButton, radio
@import "GSMarkupTagTextField.j"        // tokenField, searchField, comboBox
@import "GSMarkupTagIndicators.j"       // levelIndicator, stepper, progressIndicator
@import "GSMarkupTagContainers.j"       // tabView, collectionView, buttonBar, stackView, visualEffectView, popover
@import "GSMarkupTagPickers.j"          // datePicker, colorWell, segmentedControl, webView
@import "GSMarkupTagBrowsers.j"         // outlineView, browser
@import "GSMarkupTagRuleEditors.j"      // ruleEditor, predicateEditor
@import "GSMarkupTagToolbar.j"          // toolbar and items
@import "GSMarkupTagControllers.j"      // object/tree/dictionary/userDefaults/view/window controllers
@import "GSMarkupTagFoundation.j"       // predicate, sortDescriptor, number/date formatters
