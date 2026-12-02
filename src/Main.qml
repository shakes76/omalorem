import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import QtQuick.Window
import "EditorMutations.js" as EditorMutations
import "EditorMath.js" as EditorMath

ApplicationWindow {
    id: win
    width: 1280
    height: 820
    minimumWidth: 720
    minimumHeight: 520
    visible: true
    title: (backend.modified ? "* " : "") + backend.fileName + " - Omalorem"

    readonly property bool darkMode: backend.darkMode
    readonly property color pageColor: backend.themeBackground
    readonly property color textColor: backend.themeForeground
    readonly property color strongTextColor: backend.themeForeground
    readonly property color mutedColor: darkMode ? "#909191" : "#aeb1b5"
    readonly property color selectionFill: backend.themeSelection
    // The desktop's text size knob (GNOME's text-scaling-factor, which
    // `omarchy display text size` drives) anchored so its 12px default leaves
    // the app at the sizes it was designed around.
    readonly property real textScale: backend.textScale
    readonly property int editorFontPixelSize: scaledSize(20)
    readonly property int editorWidth: Math.min(
        Math.round(writerFontMetrics.averageCharacterWidth * 65),
        Math.max(360, width - Math.round(writerFontMetrics.averageCharacterWidth * 20)))
    property bool closeConfirmed: false
    property bool searchOpen: false
    property bool searchUpdating: false
    property var searchMatches: []
    property int searchMatchIndex: -1
    property url pendingOpenUrl
    property string pendingAction: ""
    property bool replaceOpen: false
    property bool awaitingPendingSave: false

    Material.theme: darkMode ? Material.Dark : Material.Light
    Material.accent: backend.themeAccent
    color: pageColor

    onClosing: function(close) {
        if (closeConfirmed || !backend.modified)
            return;

        close.accepted = false;
        pendingAction = "close";
        if (!unsavedChangesDialog.opened)
            unsavedChangesDialog.open();
    }

    function requestOpen(url) {
        if (!backend.modified) {
            backend.open(url);
            return;
        }
        pendingOpenUrl = url;
        pendingAction = "open";
        unsavedChangesDialog.open();
    }

    function completePendingAction() {
        var action = pendingAction;
        pendingAction = "";
        if (action === "close") {
            closeConfirmed = true;
            close();
        } else if (action === "open") {
            backend.open(pendingOpenUrl);
        }
        // Omalorem: a new document here (docs/SPEC.md §4.9).
        if (action === "newDocument")
            newDocumentHere.start();
    }

    FontMetrics {
        id: writerFontMetrics
        font.family: "iA Writer Mono S"
        font.pixelSize: win.editorFontPixelSize
    }

    // Every hardcoded size in the interface is expressed at text scale 1.
    function scaledSize(pixels) {
        return Math.max(1, Math.round(pixels * win.textScale));
    }

    function toggleFullScreen() {
        win.visibility = win.visibility === Window.FullScreen
            ? Window.Windowed
            : Window.FullScreen;
    }

    function updateSearch() {
        var matches = [];
        var query = searchField.text;
        if (query.length > 0) {
            var haystack = editor.text.toLocaleLowerCase();
            var needle = query.toLocaleLowerCase();
            var position = 0;
            while ((position = haystack.indexOf(needle, position)) !== -1) {
                matches.push(position);
                position += Math.max(1, needle.length);
            }
        }
        searchMatches = matches;
        searchMatchIndex = matches.length > 0 ? 0 : -1;
        showSearchMatch();
    }

    function showSearchMatch() {
        var start = searchMatchIndex >= 0 ? searchMatches[searchMatchIndex] : -1;
        searchUpdating = true;
        backend.setSearchHighlight(searchField.text, start);
        if (start >= 0) {
            editor.select(start, start + searchField.text.length);
            editorFlick.ensureCursorVisible();
        }
        searchUpdating = false;
    }

    function moveSearch(direction) {
        if (searchMatches.length === 0)
            return;
        searchMatchIndex = (searchMatchIndex + direction + searchMatches.length)
                           % searchMatches.length;
        showSearchMatch();
    }

    function closeSearch() {
        searchOpen = false;
        searchUpdating = true;
        backend.setSearchHighlight("", -1);
        editor.deselect();
        searchUpdating = false;
        replaceOpen = false;
        editor.forceActiveFocus();
    }

    Shortcut {
        sequence: "Ctrl+S"
        context: Qt.ApplicationShortcut
        onActivated: backend.save()
    }

    Shortcut {
        sequence: "Ctrl+H"
        context: Qt.ApplicationShortcut
        onActivated: {
            searchOpen = true;
            replaceOpen = true;
            searchField.forceActiveFocus();
            searchField.selectAll();
        }
    }

    Shortcut {
        sequence: "Ctrl+B"
        context: Qt.WindowShortcut
        onActivated: editor.wrapSelection("**", "**")
    }

    Shortcut {
        sequence: "Ctrl+I"
        context: Qt.WindowShortcut
        onActivated: editor.wrapSelection("*", "*")
    }

    Shortcut {
        sequence: "Ctrl+K"
        context: Qt.WindowShortcut
        onActivated: editor.insertLink()
    }

    Shortcut {
        sequence: "Ctrl+?"
        context: Qt.ApplicationShortcut
        onActivated: shortcutsDialog.open()
    }

    Shortcut {
        sequence: "Ctrl+O"
        context: Qt.ApplicationShortcut
        onActivated: backend.openDialog()
    }

    Shortcut {
        sequence: "Ctrl+N"
        context: Qt.ApplicationShortcut
        onActivated: backend.newWindow()
    }

    Shortcut {
        sequence: "Ctrl+Shift+S"
        context: Qt.ApplicationShortcut
        onActivated: backend.saveAsDialog()
    }

    Shortcut {
        sequence: "Ctrl+P"
        context: Qt.ApplicationShortcut
        onActivated: backend.printDocument()
    }

    Shortcut {
        sequences: ["Meta+F", "F11"]
        context: Qt.ApplicationShortcut
        onActivated: toggleFullScreen()
    }

    Shortcut {
        sequence: "Ctrl+Z"
        context: Qt.WindowShortcut
        onActivated: editor.undo()
    }

    Shortcut {
        sequences: ["Ctrl+Shift+Z", "Ctrl+Y"]
        context: Qt.WindowShortcut
        onActivated: editor.redo()
    }

    Shortcut {
        sequence: "Ctrl+F"
        context: Qt.ApplicationShortcut
        onActivated: {
            searchOpen = true;
            searchField.forceActiveFocus();
            searchField.selectAll();
        }
    }

    Shortcut {
        sequence: "Ctrl+G"
        context: Qt.ApplicationShortcut
        enabled: win.searchOpen
        onActivated: win.moveSearch(1)
    }

    Connections {
        target: backend

        function onOpenDialogRequested() {
            openFileDialog.open();
        }

        function onSaveDialogRequested(suggestedUrl) {
            saveFileDialog.selectedFile = suggestedUrl;
            saveFileDialog.open();
        }

        function onCloseAfterSave() {
            win.closeConfirmed = true;
            win.close();
        }

        function onSaveSucceeded() {
            win.awaitingPendingSave = false;
            if (win.pendingAction !== "")
                win.completePendingAction();
        }

        function onExternalChangeDetected(deleted, locallyModified) {
            externalChangeDialog.deleted = deleted;
            externalChangeDialog.locallyModified = locallyModified;
            externalChangeDialog.open();
        }
    }

    Dialogs.FileDialog {
        id: openFileDialog
        title: "Open File"
        fileMode: Dialogs.FileDialog.OpenFile
        nameFilters: ["Markdown files (*.md *.markdown)", "All files (*)"]
        onAccepted: win.requestOpen(selectedFile)
    }

    Dialogs.FileDialog {
        id: saveFileDialog
        title: "Save File"
        fileMode: Dialogs.FileDialog.SaveFile
        nameFilters: ["Markdown files (*.md *.markdown)", "All files (*)"]
        onAccepted: backend.saveAs(selectedFile)
        onRejected: {
            backend.fileDialogCanceled();
            win.awaitingPendingSave = false;
            win.pendingAction = "";
        }
    }

    UnsavedChangesDialog {
        id: unsavedChangesDialog
        fileName: backend.fileName
        darkMode: win.darkMode
        textScale: win.textScale
        textColor: win.textColor
        strongTextColor: win.strongTextColor
        activeButtonColor: backend.themeAccent
        containerWidth: win.width
        containerHeight: win.height

        onDiscardRequested: {
            backend.discardRecovery();
            win.completePendingAction();
        }

        onSaveRequested: {
            win.awaitingPendingSave = true;
            backend.save();
        }
        onCancelRequested: win.pendingAction = ""
    }

    ExternalChangeDialog {
        id: externalChangeDialog
        darkMode: win.darkMode
        textScale: win.textScale
        textColor: win.textColor
        strongTextColor: win.strongTextColor
        containerWidth: win.width
        containerHeight: win.height

        onKeepRequested: backend.keepExternalVersion()
        onReloadRequested: backend.reloadFromDisk()
    }

    Dialog {
        id: shortcutsDialog
        modal: true
        title: "Keyboard shortcuts"
        standardButtons: Dialog.Close
        anchors.centerIn: parent
        contentItem: Label {
            text: "Ctrl+S  Save\nCtrl+Shift+S  Save As\nCtrl+O  Open\nCtrl+N  New Window\nCtrl+Shift+N  New Document\nCtrl+Shift+C  Spell Check\nCtrl+F  Find\nCtrl+H  Find and Replace\nCtrl+B  Bold\nCtrl+I  Italic\nCtrl+K  Link\nCtrl+M  Inline Math\nCtrl+Shift+M  Display Math\nCtrl+P  Print\nCtrl+Shift+P  Export PDF\nCtrl+E  Preview\nCtrl+Shift+T  Preview Font\nCtrl+- / Ctrl+=  Text Size\nCtrl+0  Text Size Reset\nCtrl+Shift+W  Wide Column\nAlt+Left / Alt+Right  Back / Forward\nF11 / Super+F  Fullscreen\nCtrl+?  Shortcuts"
            lineHeight: 1.5
        }
    }

    Item {
        anchors.fill: parent

        Flickable {
            id: editorFlick
            anchors.fill: parent
            anchors.leftMargin: 24
            anchors.rightMargin: 24
            clip: true
            contentWidth: width
            contentHeight: Math.max(height, editor.y + editor.implicitHeight + 220)
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
                // Wheel scrolling moves contentY directly rather than
                // flicking the Flickable, so the bar has to be told about
                // that activity; linger briefly after the last event.
                active: hovered || pressed || wheelScroll.running || scrollLinger.running
                // Stop above the footer strip so the bar doesn't overlap
                // the word count in the bottom-right corner. Padding and
                // inset, not anchors: the attached-ScrollBar layout overrides
                // anchors. Padding stops the thumb, the inset the track.
                bottomPadding: win.scaledSize(32)
                bottomInset: win.scaledSize(32)
            }

            Timer {
                id: scrollLinger
                interval: 600
            }

            // Flickable turns a wheel notch into a flick sized by the small
            // application font, which crawls next to a browser. Reproduce
            // Chromium's wheel physics instead (cc::ScrollOffsetAnimationCurve):
            // each notch moves 3 lines of 40px towards a running target, the
            // animation gets shorter as the outstanding distance grows, and a
            // notch landing mid-animation carries the current velocity into
            // the new curve, so sustained spinning keeps picking up speed.
            readonly property real wheelStep: win.scaledSize(120)

            FrameAnimation {
                id: wheelScroll
                running: false

                property real startY: 0
                property real targetY: 0
                property real duration: 0.2
                // Cubic bezier easing; ease-in-out (0.42, 0, 0.58, 1) for a
                // fresh scroll, with y1 tilted on retarget so the curve's
                // initial slope matches the velocity it inherits.
                property real cx1: 0.42
                property real cy1: 0
                readonly property real cx2: 0.58
                readonly property real cy2: 1

                onTriggered: {
                    var x = elapsedTime / duration;
                    if (x >= 1) {
                        editorFlick.contentY = editorFlick.snapToPixel(targetY);
                        stop();
                        return;
                    }
                    editorFlick.contentY = editorFlick.snapToPixel(
                        startY + (targetY - startY) * curveY(solveCurve(x)));
                }

                function begin(from, to, dur, slope) {
                    startY = from;
                    targetY = to;
                    duration = dur;
                    cx1 = 0.42;
                    cy1 = 0.42 * Math.max(-1000, Math.min(1000, slope));
                    restart();
                }

                function retarget(newTarget) {
                    var s = solveCurve(Math.min(1, elapsedTime / duration));
                    var pos = startY + (targetY - startY) * curveY(s);
                    var delta = newTarget - pos;
                    if (Math.abs(delta) < 0.5) {
                        editorFlick.contentY = newTarget;
                        stop();
                        return;
                    }

                    var velocity = curveDY(s) / Math.max(1e-6, curveDX(s))
                        * (targetY - startY) / duration;
                    var dur = editorFlick.wheelDuration(delta);
                    // When already moving faster than the eased curve would,
                    // bound the duration by the time to target at the current
                    // velocity; the 2.5x covers the ease-out tail.
                    if (velocity !== 0 && delta / velocity > 0)
                        dur = Math.min(dur, delta / velocity * 2.5);
                    begin(pos, newTarget, dur, velocity * dur / delta);
                }

                // Cubic bezier through (0,0), (cx1,cy1), (cx2,cy2), (1,1),
                // evaluated by Newton-solving the curve parameter from x.
                function curveX(s) { return 3 * s * (1 - s) * ((1 - s) * cx1 + s * cx2) + s * s * s; }
                function curveY(s) { return 3 * s * (1 - s) * ((1 - s) * cy1 + s * cy2) + s * s * s; }
                function curveDX(s) { return 3 * (1 - s) * (1 - s) * cx1 + 6 * (1 - s) * s * (cx2 - cx1) + 3 * s * s * (1 - cx2); }
                function curveDY(s) { return 3 * (1 - s) * (1 - s) * cy1 + 6 * (1 - s) * s * (cy2 - cy1) + 3 * s * s * (1 - cy2); }

                function solveCurve(x) {
                    var s = x;
                    for (var i = 0; i < 8; ++i) {
                        var error = curveX(s) - x;
                        if (Math.abs(error) < 0.001)
                            break;
                        var d = curveDX(s);
                        if (Math.abs(d) < 1e-6)
                            break;
                        s = Math.max(0, Math.min(1, s - error / d));
                    }
                    return s;
                }
            }

            WheelHandler {
                // Wayland compositors route every pointer's scroll through
                // one seat device that Qt classifies as a touchpad, so the
                // device type cannot tell a mouse wheel from two-finger
                // scrolling. Distinguish by event shape instead: discrete
                // wheel notches arrive with only angleDelta set, while
                // finger scrolling carries pixel-precise pixelDelta.
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: function(wheel) {
                    scrollLinger.restart();
                    if (wheel.pixelDelta.y !== 0)
                        editorFlick.scrollTo(editorFlick.clampContentY(editorFlick.contentY - wheel.pixelDelta.y));
                    else
                        editorFlick.scrollByWheel(wheel);
                    wheel.accepted = true;
                }
            }

            onMovementStarted: wheelScroll.stop()

            function scrollByWheel(wheel) {
                // High-resolution wheels report fractional notches; feed
                // those through the same animated path, like Chromium does
                // for every wheel-source event.
                var notches = wheel.angleDelta.y / 120;
                if (notches === 0)
                    return;

                if (wheelScroll.running) {
                    wheelScroll.retarget(clampContentY(wheelScroll.targetY - notches * wheelStep));
                    return;
                }

                var target = clampContentY(contentY - notches * wheelStep);
                if (target !== contentY)
                    wheelScroll.begin(contentY, target, wheelDuration(target - contentY), 0);
            }

            // Chromium's inverse-delta duration: 200ms for a single notch,
            // ramping down to 100ms once 480px are outstanding.
            function wheelDuration(delta) {
                var pixels = Math.abs(delta) / win.textScale;
                return Math.max(6, Math.min(12, 14 - pixels / 60)) / 60;
            }

            function clampContentY(y) {
                return Math.max(0, Math.min(Math.max(0, contentHeight - height), y));
            }

            // Whole device pixels keep natively hinted glyphs from
            // re-rasterizing mid-animation, which reads as shimmer.
            function snapToPixel(y) {
                return Math.round(y * Screen.devicePixelRatio) / Screen.devicePixelRatio;
            }

            // Jump to a position, abandoning any wheel animation still running.
            function scrollTo(y) {
                wheelScroll.stop();
                contentY = snapToPixel(y);
            }

            // Keep the editing caret within the viewport so writing past the
            // bottom edge scrolls the page along with the text.
            function ensureCursorVisible() {
                var margin = win.editorFontPixelSize * 2;
                var cursorTop = editor.y + editor.cursorRectangle.y;
                var cursorBottom = cursorTop + editor.cursorRectangle.height;
                var maxContentY = Math.max(0, contentHeight - height);

                if (cursorBottom + margin > contentY + height)
                    scrollTo(Math.min(maxContentY, cursorBottom + margin - height));
                else if (cursorTop - margin < contentY)
                    scrollTo(Math.max(0, cursorTop - margin));
            }

            TextEdit {
                id: editor
                objectName: "sourceEditor"
                x: Math.round((editorFlick.width - width) / 2)
                y: Math.max(42, Math.round(win.height * 0.05))
                width: win.editorWidth
                height: Math.max(editorFlick.height - y - 96, implicitHeight + 20)
                text: ""
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                selectByMouse: true
                persistentSelection: true
                activeFocusOnPress: true
                color: win.textColor
                selectedTextColor: win.strongTextColor
                selectionColor: win.selectionFill
                font.family: "iA Writer Mono S"
                font.pixelSize: win.editorFontPixelSize
                font.weight: Font.Normal
                // Native rendering hints glyphs to the pixel grid, which is
                // crispest at whole scale factors but misplaces and unevenly
                // rasterizes glyphs at fractional ones (and goes stale when
                // the compositor delivers the fractional scale after the
                // first frame). Fall back to Qt's scalable renderer there.
                renderType: Screen.devicePixelRatio % 1 === 0 ? TextEdit.NativeRendering : TextEdit.QtRendering
                cursorDelegate: Rectangle {
                    width: 1
                    color: win.strongTextColor
                }
                onCursorRectangleChanged: editorFlick.ensureCursorVisible()

                function replaceSelectionWith(replacement) {
                    var start = Math.min(selectionStart, selectionEnd);
                    var end = Math.max(selectionStart, selectionEnd);
                    EditorMutations.replaceRange(editor, start, end, replacement);
                }

                function wrapSelection(before, after) {
                    forceActiveFocus();
                    var start = Math.min(selectionStart, selectionEnd);
                    var end = Math.max(selectionStart, selectionEnd);
                    var selected = text.slice(start, end);
                    EditorMutations.replaceRange(editor, start, end,
                                                 before + selected + after,
                                                 before.length,
                                                 before.length + selected.length);
                }

                function insertLink() {
                    var start = Math.min(selectionStart, selectionEnd);
                    var end = Math.max(selectionStart, selectionEnd);
                    var selected = text.slice(start, end);
                    var url = backend.clipboardUrl();
                    var label = selected.length > 0 ? selected : "link text";
                    var destination = url.length > 0 ? url : "https://";
                    var escapedLabel = escapeMarkdownLinkText(label);
                    var markdown = "[" + escapedLabel + "](" + escapeMarkdownLinkDestination(destination) + ")";
                    if (selected.length === 0) {
                        EditorMutations.replaceRange(editor, start, end, markdown,
                                                     1, 1 + escapedLabel.length);
                    } else if (url.length === 0) {
                        EditorMutations.replaceRange(editor, start, end, markdown,
                                                     escapedLabel.length + 3,
                                                     markdown.length - 1);
                    } else {
                        EditorMutations.replaceRange(editor, start, end, markdown);
                    }
                }

                function smartReturn(softBreak) {
                    if (softBreak) {
                        replaceSelectionWith("\n");
                        return;
                    }
                    var lineStart = text.lastIndexOf("\n", cursorPosition - 1) + 1;
                    var line = text.slice(lineStart, cursorPosition);
                    var before = text.slice(0, cursorPosition);
                    var fences = (before.match(/^\s*```/gm) || []).length;
                    if ((fences % 2) === 1) {
                        replaceSelectionWith("\n");
                        return;
                    }
                    // Omalorem editor math: inside an open $$ or \[ block, as in a fence.
                    if (backend.displayMathOpenAt(cursorPosition)) {
                        replaceSelectionWith("\n");
                        return;
                    }
                    var match = line.match(/^(\s*)([-+*]|\d+[.)]|>+)\s+(.*)$/);
                    if (match) {
                        if (match[3].length === 0) {
                            EditorMutations.replaceRange(editor, lineStart,
                                                         cursorPosition, "\n");
                        } else {
                            var marker = match[2];
                            if (/^\d/.test(marker))
                                marker = (parseInt(marker) + 1) + marker.slice(-1);
                            replaceSelectionWith("\n" + match[1] + marker + " ");
                        }
                        return;
                    }
                    replaceSelectionWith("\n\n");
                }

                function escapeMarkdownLinkText(linkText) {
                    return linkText.replace(/\\/g, "\\\\")
                                   .replace(/\[/g, "\\[")
                                   .replace(/\]/g, "\\]");
                }

                function escapeMarkdownLinkDestination(linkUrl) {
                    return linkUrl.replace(/\\/g, "\\\\")
                                  .replace(/\(/g, "\\(")
                                  .replace(/\)/g, "\\)");
                }

                function pasteClipboardUrlAsMarkdownLink() {
                    var start = Math.min(selectionStart, selectionEnd);
                    var end = Math.max(selectionStart, selectionEnd);
                    if (start === end)
                        return false;

                    var url = backend.clipboardUrl();
                    if (url === "")
                        return false;

                    var selected = text.slice(start, end);
                    var leading = selected.match(/^\s*/)[0];
                    var trailing = selected.match(/\s*$/)[0];
                    var linkText = selected.slice(leading.length,
                                                  selected.length - trailing.length);
                    if (linkText === "")
                        return false;

                    replaceSelectionWith(leading + "[" + escapeMarkdownLinkText(linkText) + "]("
                                         + escapeMarkdownLinkDestination(url) + ")" + trailing);
                    return true;
                }

                function pasteClipboardAsPlainText() {
                    var pastedText = backend.clipboardText();
                    if (pastedText.length > 0)
                        replaceSelectionWith(pastedText);
                }

                function skipHiddenForward(position) {
                    var pos = position;
                    var ranges = backend.hiddenRangesAt(pos);
                    for (var i = 0; i < ranges.length; i++) {
                        if (pos >= ranges[i].start && pos < ranges[i].end) {
                            pos = ranges[i].end;
                            i = -1;
                        }
                    }
                    return pos;
                }

                function skipHiddenBackward(position) {
                    var pos = position;
                    var ranges = backend.hiddenRangesAt(pos);
                    for (var i = ranges.length - 1; i >= 0; i--) {
                        if (pos > ranges[i].start && pos <= ranges[i].end) {
                            pos = ranges[i].start;
                            i = ranges.length;
                        }
                    }
                    return pos;
                }

                function moveCursorVisibly(direction) {
                    if (selectionStart !== selectionEnd) {
                        cursorPosition = direction > 0
                            ? Math.max(selectionStart, selectionEnd)
                            : Math.min(selectionStart, selectionEnd);
                        return;
                    }

                    var pos = Math.max(0, Math.min(text.length, cursorPosition + direction));
                    cursorPosition = direction > 0
                        ? skipHiddenForward(pos)
                        : skipHiddenBackward(pos);
                }

                function movePage(direction, extendSelection) {
                    var pageStep = Math.max(win.editorFontPixelSize,
                                            editorFlick.height - win.editorFontPixelSize * 2);
                    var rect = cursorRectangle;
                    var targetY = rect.y + rect.height / 2 + direction * pageStep;
                    var target = positionAt(rect.x, Math.max(0, targetY));
                    if (extendSelection)
                        moveCursorSelection(target, TextEdit.SelectCharacters);
                    else
                        cursorPosition = target;
                }

                function deleteParagraphBreakBehindCursor() {
                    if (selectionStart !== selectionEnd || cursorPosition < 2)
                        return false;

                    if (text.slice(cursorPosition - 2, cursorPosition) !== "\n\n")
                        return false;

                    var start = cursorPosition - 2;
                    remove(start, cursorPosition);
                    cursorPosition = start;
                    return true;
                }

                Keys.priority: Keys.BeforeItem
                Keys.onPressed: function(event) {
                    var pasteKey = (event.key === Qt.Key_V)
                        && (event.modifiers & Qt.ControlModifier)
                        && !(event.modifiers & (Qt.AltModifier | Qt.MetaModifier | Qt.ShiftModifier));
                    var shiftInsert = (event.key === Qt.Key_Insert)
                        && (event.modifiers & Qt.ShiftModifier)
                        && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier));
                    if (pasteKey || shiftInsert) {
                        if (!pasteClipboardUrlAsMarkdownLink())
                            pasteClipboardAsPlainText();
                        event.accepted = true;
                        return;
                    }

                    var returnKey = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
                    var commandModifier = event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier);
                    if (returnKey && !commandModifier) {
                        smartReturn(event.modifiers & Qt.ShiftModifier);
                        event.accepted = true;
                    } else if (!commandModifier && event.key === Qt.Key_Backspace
                               && deleteParagraphBreakBehindCursor()) {
                        event.accepted = true;
                    } else if (!commandModifier && !(event.modifiers & Qt.ShiftModifier)
                               && event.key === Qt.Key_Right) {
                        moveCursorVisibly(1);
                        event.accepted = true;
                    } else if (!commandModifier && !(event.modifiers & Qt.ShiftModifier)
                               && event.key === Qt.Key_Left) {
                        moveCursorVisibly(-1);
                        event.accepted = true;
                    } else if (!commandModifier
                               && (event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp)) {
                        movePage(event.key === Qt.Key_PageDown ? 1 : -1,
                                 event.modifiers & Qt.ShiftModifier);
                        event.accepted = true;
                    }
                }

                // Omalorem spell check (docs/SPEC.md §4.10): only the right
                // button, so selecting, placing the caret and dragging stay
                // the TextEdit's. Anything that is not an unknown word is
                // left alone, which is what the editor did before.
                MouseArea {
                    objectName: "editorContextArea"
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton
                    onClicked: function(mouse) {
                        var position = editor.positionAt(mouse.x, mouse.y);
                        if (!spellCheck.openAt(position, mouse.x, mouse.y))
                            mouse.accepted = false;
                    }
                }

                onTextChanged: {
                    if (win.searchUpdating)
                        return;
                    var contentChanged = backend.editorTextChanged();
                    if (win.searchOpen && contentChanged)
                        win.updateSearch();
                }

                Text {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    text: "# Start writing"
                    visible: editor.text.length === 0 && !editor.activeFocus
                    color: win.mutedColor
                    font.family: editor.font.family
                    font.pixelSize: editor.font.pixelSize
                    font.weight: editor.font.weight
                }

                Component.onCompleted: {
                    backend.attachDocument(textDocument);
                    forceActiveFocus();
                }
            }
        }

        Row {
            id: footerStatus
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.leftMargin: 12
            anchors.bottomMargin: 10
            spacing: 12
            opacity: 0.55

            FooterIconButton {
                objectName: "saveButton"
                iconName: "save"
                iconColor: win.mutedColor
                tooltip: "Save"
                onClicked: backend.save()
            }

            FooterIconButton {
                objectName: "openButton"
                iconName: "open"
                iconColor: win.mutedColor
                tooltip: "Open"
                onClicked: backend.openDialog()
            }

            // Omalorem preview: shows or hides the preview window.
            FooterIconButton {
                objectName: "previewButton"
                visible: backend.previewAvailable
                iconName: "preview"
                iconColor: win.mutedColor
                tooltip: backend.previewVisible ? "Hide preview" : "Show preview"
                onClicked: previewIntegration.toggle()
            }

            Label {
                text: backend.status
                color: win.mutedColor
                font.family: "iA Writer Mono S"
                font.pixelSize: win.scaledSize(11)
                visible: text !== ""
                elide: Text.ElideRight
                width: Math.min(360, win.width / 3)
                height: win.scaledSize(16)
                verticalAlignment: Text.AlignVCenter
            }
        }

        Label {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 12
            anchors.bottomMargin: 10
            text: backend.wordCount + (backend.wordCount === 1 ? " Word" : " Words")
            color: win.mutedColor
            opacity: 0.75
            font.family: "iA Writer Mono S"
            font.pixelSize: win.scaledSize(11)
        }


        Pane {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 12
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            height: win.scaledSize(win.replaceOpen ? 104 : 56)
            visible: win.searchOpen
            z: 10
            leftPadding: 16
            rightPadding: 8
            topPadding: 0
            bottomPadding: 0
            Material.elevation: 8

            background: Rectangle {
                radius: 9
                color: win.darkMode ? "#22221f" : "#fffef2"
            }

            RowLayout {
                anchors.fill: parent
                spacing: 8

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    TextInput {
                        id: searchField
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        height: win.replaceOpen ? parent.height / 2 : parent.height
                        verticalAlignment: TextInput.AlignVCenter
                        selectByMouse: true
                        color: win.textColor
                        selectionColor: win.selectionFill
                        selectedTextColor: win.strongTextColor
                        font.pixelSize: win.scaledSize(17)
                        clip: true
                        onTextChanged: win.updateSearch()
                        Keys.onReturnPressed: function(event) {
                            win.moveSearch((event.modifiers & Qt.ShiftModifier) ? -1 : 1);
                            event.accepted = true;
                        }
                        Keys.onEscapePressed: function(event) {
                            win.closeSearch();
                            event.accepted = true;
                        }
                    }

                    TextInput {
                        id: replaceField
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: parent.height / 2
                        visible: win.replaceOpen
                        verticalAlignment: TextInput.AlignVCenter
                        color: win.textColor
                        selectionColor: win.selectionFill
                        selectedTextColor: win.strongTextColor
                        font.pixelSize: win.scaledSize(17)
                        Keys.onReturnPressed: replaceCurrentButton.clicked()
                    }

                    Label {
                        anchors.verticalCenter: replaceField.verticalCenter
                        text: "Replace with"
                        visible: win.replaceOpen && replaceField.text.length === 0
                        color: win.mutedColor
                        font.pixelSize: win.scaledSize(17)
                    }

                    Label {
                        anchors.verticalCenter: searchField.verticalCenter
                        text: "Find"
                        visible: searchField.text.length === 0
                        color: win.mutedColor
                        font.pixelSize: win.scaledSize(17)
                    }
                }

                Label {
                    Layout.preferredWidth: win.scaledSize(58)
                    Layout.fillHeight: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: win.searchMatches.length === 0
                        ? "0/0"
                        : (win.searchMatchIndex + 1) + "/" + win.searchMatches.length
                    color: win.darkMode ? win.textColor : "#62635f"
                    font.pixelSize: win.scaledSize(16)
                }

                Button {
                    id: replaceCurrentButton
                    visible: win.replaceOpen
                    text: "Replace"
                    onClicked: {
                        if (win.searchMatchIndex < 0) return;
                        var start = win.searchMatches[win.searchMatchIndex];
                        EditorMutations.replaceRange(editor, start,
                                                     start + searchField.text.length,
                                                     replaceField.text);
                        win.updateSearch();
                    }
                }

                Button {
                    visible: win.replaceOpen
                    text: "All"
                    onClicked: {
                        if (searchField.text.length === 0) return;
                        for (var i = win.searchMatches.length - 1; i >= 0; --i) {
                            var start = win.searchMatches[i];
                            EditorMutations.replaceRange(editor, start,
                                                         start + searchField.text.length,
                                                         replaceField.text);
                        }
                        win.updateSearch();
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 34
                    color: win.darkMode ? "#6f6f62" : "#d5d56e"
                }

                SearchIconButton {
                    iconName: "up"
                    iconColor: win.darkMode ? win.textColor : "#62635f"
                    onClicked: win.moveSearch(-1)
                }

                SearchIconButton {
                    iconName: "down"
                    iconColor: win.darkMode ? win.textColor : "#62635f"
                    onClicked: win.moveSearch(1)
                }

                SearchIconButton {
                    iconName: "close"
                    iconColor: win.darkMode ? win.textColor : "#62635f"
                    onClicked: win.closeSearch()
                }
            }
        }
    }

    // --- Omalorem text size (docs/SPEC.md §4.3) ------------------------------
    // Omalorem's own size, on top of the desktop's: 10% a step, both windows
    // together. main.cpp applies it; Backend saves it.
    Item {
        id: viewScale
        objectName: "viewScale"

        function step(steps) {
            backend.stepViewScale(steps);
            backend.previewReportStatus("Text size " + Math.round(backend.viewScale * 100) + "%");
        }

        Shortcut {
            sequences: ["Ctrl+=", "Ctrl++"]
            context: Qt.ApplicationShortcut
            onActivated: viewScale.step(1)
        }

        Shortcut {
            sequence: "Ctrl+-"
            context: Qt.ApplicationShortcut
            onActivated: viewScale.step(-1)
        }

        Shortcut {
            sequence: "Ctrl+0"
            context: Qt.ApplicationShortcut
            onActivated: {
                backend.resetViewScale();
                backend.previewReportStatus("Text size follows the desktop");
            }
        }
    }

    // --- Omalorem spell check (docs/SPEC.md §4.10) -------------------------
    // The underline is the highlighter's; this is the toggle and the menu that
    // offers corrections. The menu opens on an unknown word and nowhere else,
    // so right-clicking anything else behaves exactly as it did.
    Item {
        id: spellCheck
        objectName: "spellCheck"

        // What the menu is currently offering, from backend.misspellingAt().
        property var current: null

        function openAt(position, x, y) {
            var found = backend.misspellingAt(position);
            if (!found || found.word === undefined)
                return false;
            current = found;
            spellMenu.popup(x, y);
            return true;
        }

        function replaceWith(replacement) {
            if (!current)
                return;
            backend.replaceTextAsOneEdit(current.start,
                                         current.start + current.length,
                                         replacement);
            current = null;
        }

        Shortcut {
            sequence: "Ctrl+Shift+C"
            context: Qt.ApplicationShortcut
            onActivated: {
                backend.toggleSpellCheck();
                if (!backend.spellCheck) {
                    backend.previewReportStatus("Spell check off");
                } else if (backend.spellLanguage() !== "") {
                    // Name the dictionary: a desktop set to en_US marks
                    // British and Australian spelling wrong, and the writer
                    // should learn that here and not from a red "colour".
                    backend.previewReportStatus("Spell check on ("
                                                + backend.spellLanguage() + ")");
                }
            }
        }

        Menu {
            id: spellMenu
            objectName: "spellMenu"

            readonly property color textColor: backend.themeForeground
            readonly property color mutedColor: backend.darkMode ? "#909191" : "#aeb1b5"

            background: Rectangle {
                implicitWidth: 200
                color: backend.themeBackground
                border.color: spellMenu.mutedColor
                border.width: 1
            }

            delegate: MenuItem {
                id: spellMenuItem
                implicitHeight: 32
                contentItem: Text {
                    text: spellMenuItem.text
                    color: spellMenuItem.enabled ? spellMenu.textColor : spellMenu.mutedColor
                    font.family: "iA Writer Mono S"
                    font.pixelSize: 14
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    color: spellMenuItem.highlighted ? backend.themeSelection : "transparent"
                }
            }

            Instantiator {
                model: spellCheck.current ? spellCheck.current.suggestions : []
                delegate: MenuItem {
                    objectName: "spellSuggestion"
                    text: modelData
                    onTriggered: spellCheck.replaceWith(modelData)
                }
                onObjectAdded: (index, object) => spellMenu.insertItem(index, object)
                onObjectRemoved: (index, object) => spellMenu.removeItem(object)
            }

            MenuItem {
                objectName: "spellNoSuggestions"
                text: "No suggestions"
                enabled: false
                height: visible ? implicitHeight : 0
                visible: !spellCheck.current
                         || spellCheck.current.suggestions.length === 0
            }

            MenuSeparator {}

            MenuItem {
                objectName: "spellAddToDictionary"
                text: "Add to dictionary"
                onTriggered: {
                    backend.addToDictionary(spellCheck.current.word);
                    spellCheck.current = null;
                }
            }

            MenuItem {
                objectName: "spellIgnore"
                text: "Ignore in this document"
                onTriggered: {
                    backend.ignoreWord(spellCheck.current.word);
                    spellCheck.current = null;
                }
            }
        }
    }

    // --- Omalorem new document here (docs/SPEC.md §4.9) --------------------
    // Ctrl+N starts a second process; this empties the window already open.
    // The unsaved-changes question goes through Omawrite's own pendingAction
    // path, so Save, Discard and Cancel behave exactly as they do for Ctrl+O.
    Item {
        id: newDocumentHere
        objectName: "newDocumentHere"

        // Empties the window and leaves it ready to type in. The caret, the
        // scroll and the undo stack all come right from Backend::newDocument;
        // the focus does not. The unsaved-changes dialog takes focus on its
        // way through and Qt does not hand it back when it closes, so without
        // this the window shows the "# Start writing" placeholder and no
        // caret at all until the first keystroke puts focus back.
        function start() {
            backend.newDocument();
            editor.forceActiveFocus();
        }

        function request() {
            if (!backend.modified) {
                newDocumentHere.start();
                return;
            }
            win.pendingAction = "newDocument";
            if (!unsavedChangesDialog.opened)
                unsavedChangesDialog.open();
        }

        Shortcut {
            sequence: "Ctrl+Shift+N"
            context: Qt.ApplicationShortcut
            onActivated: newDocumentHere.request()
        }
    }

    // --- Omalorem wide column (docs/SPEC.md §4.6) --------------------------
    // Upstream reserves 10 characters a side and stops the column at 65
    // characters, which together spend a third of a window shared with the
    // preview. This gives that space back: a 24 px gutter and 80 characters.
    // The Binding overrides upstream's own editorWidth binding and Qt
    // restores it when the mode goes off, so nothing of Omawrite's layout is
    // copied here. The preview follows through the bridge.
    Item {
        id: wideColumn
        objectName: "wideColumn"

        Binding {
            target: editor
            property: "width"
            when: backend.wideColumn
            value: backend.editorColumnWidth(writerFontMetrics.averageCharacterWidth,
                                             win.width, true)
        }

        Shortcut {
            sequence: "Ctrl+Shift+W"
            context: Qt.ApplicationShortcut
            onActivated: {
                backend.toggleWideColumn();
                backend.previewReportStatus(backend.wideColumn ? "Wide column"
                                                               : "Normal column");
            }
        }
    }

    // --- Omalorem document history (docs/SPEC.md §4.5) -----------------------
    // The documents visited in this window. Backend keeps the list; this block
    // says when a document has opened, where the caret was before leaving one,
    // and puts it back on the way back.
    Item {
        id: documentHistory
        objectName: "documentHistory"

        function go(delta) {
            var target = backend.previewHistoryGo(delta, editor.cursorPosition);
            if (String(target).length === 0) {
                backend.previewReportStatus(delta < 0 ? "Nowhere to go back to."
                                                      : "Nowhere to go forward to.");
                return;
            }
            win.requestOpen(target);
        }

        Shortcut {
            sequence: "Alt+Left"
            context: Qt.ApplicationShortcut
            onActivated: documentHistory.go(-1)
        }

        Shortcut {
            sequence: "Alt+Right"
            context: Qt.ApplicationShortcut
            onActivated: documentHistory.go(1)
        }

        Connections {
            target: backend

            // A document has finished opening, whatever asked for it.
            function onFileUrlChanged() {
                backend.previewHistoryVisited();
            }

            // Ctrl+O and the footer button leave this document too.
            function onOpenDialogRequested() {
                backend.previewHistoryPrepare(editor.cursorPosition);
            }

            function onPreviewHistoryRestored(caret) {
                editor.cursorPosition = Math.min(caret, editor.text.length);
                editorFlick.ensureCursorVisible();
            }
        }
    }

    // --- Omalorem editor math ------------------------------------------------
    // Ctrl+M and Ctrl+Shift+M (docs/SPEC.md §4.2). Editing shortcuts, like
    // Ctrl+B: they act in the editor window only, in every build, with or
    // without the preview. The edits themselves are in EditorMath.js.
    Item {
        id: editorMath
        objectName: "editorMath"

        function apply(edit) {
            editor.forceActiveFocus();
            if (!backend.replaceTextAsOneEdit(edit.start, edit.end, edit.replacement)) {
                EditorMutations.replaceRange(editor, edit.start, edit.end, edit.replacement,
                                             edit.selectionStart, edit.selectionEnd);
                return;
            }
            if (edit.selectionStart === edit.selectionEnd)
                editor.cursorPosition = edit.start + edit.selectionStart;
            else
                editor.select(edit.start + edit.selectionStart, edit.start + edit.selectionEnd);
        }

        Shortcut {
            sequence: "Ctrl+M"
            context: Qt.WindowShortcut
            onActivated: editorMath.apply(EditorMath.inlineMath(
                editor.text, editor.selectionStart, editor.selectionEnd))
        }

        Shortcut {
            sequence: "Ctrl+Shift+M"
            context: Qt.WindowShortcut
            onActivated: editorMath.apply(EditorMath.displayMath(
                editor.text, editor.selectionStart, editor.selectionEnd))
        }
    }

    // --- Omalorem preview ---------------------------------------------------
    // Everything the preview needs from this window, in one additive block:
    // Ctrl+E, the text feed, and the preview window, loaded the first time
    // the preview is shown. The preview's own behaviour (find, F11, closing)
    // lives in its files. See docs/SPEC.md §4.1 and §5.3.
    Item {
        id: previewIntegration
        objectName: "previewIntegration"

        function toggle() {
            if (backend.previewAvailable)
                backend.previewVisible = !backend.previewVisible;
        }

        Shortcut {
            sequence: "Ctrl+E"
            context: Qt.ApplicationShortcut
            onActivated: previewIntegration.toggle()
        }

        // Switches the preview's prose between Mono and Quattro; the editor
        // keeps its own font.
        Shortcut {
            sequence: "Ctrl+Shift+T"
            context: Qt.ApplicationShortcut
            enabled: backend.previewAvailable
            onActivated: backend.previewFont = backend.previewFont === "quattro" ? "mono" : "quattro"
        }

        Connections {
            target: editor
            enabled: backend.previewAvailable

            function onTextChanged() {
                backend.previewEditorTextChanged();
            }
        }

        // PDF export and print (docs/SPEC.md §5.5) go through the preview
        // page, so the math is rendered. The preview window is loaded for
        // them even while hidden; it then stays hidden, and stays loaded.
        property var pendingOutput: null

        function requestOutput(request) {
            if (!backend.previewAvailable)
                return;
            if (previewWindowLoader.item) {
                previewWindowLoader.item.produce(request);
                return;
            }
            pendingOutput = request;
            previewWindowLoader.forced = true;
            previewWindowLoader.load();
        }

        // A link to another document in this folder (docs/SPEC.md §4.5).
        // The fragment of notes.md#results is applied once that document has
        // rendered, which the bridge's render revision announces.
        property string pendingFragment: ""

        Connections {
            target: backend.previewAvailable ? backend.previewBridge : null

            function onDocumentLinkRequested(url, fragment) {
                if (url === backend.fileUrl) {
                    backend.previewBridge.scrollTo(fragment);
                    return;
                }
                backend.previewHistoryPrepare(editor.cursorPosition);
                previewIntegration.pendingFragment = fragment;
                win.requestOpen(url);
            }

            function onDocumentLinkRefused(reason) {
                backend.previewReportStatus(reason);
            }

            function onHistoryNavigationRequested(delta) {
                documentHistory.go(delta);
            }

            function onPreviewScrolled(line) {
                previewIntegration.applyPreviewLine(line);
            }

            // The new document is on the page now.
            function onRenderedRevisionChanged() {
                if (previewIntegration.pendingFragment === "")
                    return;
                backend.previewBridge.scrollTo(previewIntegration.pendingFragment);
                previewIntegration.pendingFragment = "";
            }
        }

        Shortcut {
            sequence: "Ctrl+Shift+P"
            context: Qt.ApplicationShortcut
            enabled: backend.previewAvailable
            onActivated: backend.previewExportPdfDialog()
        }

        Dialogs.FileDialog {
            id: pdfFileDialog
            objectName: "pdfFileDialog"
            title: "Export PDF"
            fileMode: Dialogs.FileDialog.SaveFile
            defaultSuffix: "pdf"
            nameFilters: ["PDF files (*.pdf)", "All files (*)"]
            onAccepted: previewIntegration.requestOutput({ kind: "pdf", url: selectedFile })
        }

        Connections {
            target: backend
            enabled: backend.previewAvailable

            // Ctrl+P, through Backend::printDocument.
            function onPreviewPrintRequested() {
                previewIntegration.requestOutput({ kind: "print" });
            }

            function onPreviewPdfDialogRequested(suggestedUrl) {
                pdfFileDialog.selectedFile = suggestedUrl;
                pdfFileDialog.open();
            }
        }

        // Scroll sync (editor → preview): the source line at the top of the
        // editor's view, plus how far through it the view has scrolled. The
        // probe sits the editor's top margin below the view's top, which is
        // where the preview puts the matching block, so both line up with
        // their margins at the start of the document.
        // Set while the editor is being scrolled to follow the preview, so
        // that move isn't published straight back as an editor scroll.
        property bool applyingPreviewLine: false

        function updateSourceLine() {
            if (!previewWindowLoader.wanted || applyingPreviewLine)
                return;
            var y = editorFlick.contentY;
            var line = backend.previewLineAt(editor.positionAt(0, y));
            if (line.line === undefined)
                return;
            var top = editor.positionToRectangle(line.start).y;
            var endRect = editor.positionToRectangle(line.end);
            var bottom = endRect.y + endRect.height;
            var fraction = bottom > top ? Math.min(1, Math.max(0, (y - top) / (bottom - top))) : 0;
            backend.previewBridge.sourceLine = line.line + fraction;
        }

        // Preview → editor: the editor follows while the reader scrolls the
        // preview, so the passage being read is the one ready to edit. The
        // preview leads until the editor is scrolled or typed in, which puts
        // the preview back to following (preview.js).
        function applyPreviewLine(line) {
            if (!previewWindowLoader.wanted)
                return;
            var bounds = backend.previewLineBounds(Math.floor(line));
            if (bounds.start === undefined)
                return;
            var top = editor.positionToRectangle(bounds.start).y;
            var endRect = editor.positionToRectangle(bounds.end);
            var bottom = endRect.y + endRect.height;
            var y = top + (line - Math.floor(line)) * Math.max(0, bottom - top);
            // contentYChanged is delivered while the assignment runs, so the
            // guard can be dropped as soon as scrollTo() returns.
            applyingPreviewLine = true;
            editorFlick.scrollTo(editorFlick.clampContentY(y));
            applyingPreviewLine = false;
        }

        Connections {
            target: editorFlick
            enabled: previewWindowLoader.wanted

            function onContentYChanged() {
                previewIntegration.updateSourceLine();
            }
        }

        // Text and width changes move lines without scrolling the view.
        Connections {
            target: editor
            enabled: previewWindowLoader.wanted

            function onTextChanged() {
                Qt.callLater(previewIntegration.updateSourceLine);
            }
            function onWidthChanged() {
                Qt.callLater(previewIntegration.updateSourceLine);
            }
        }

        // Creating the window starts Chromium, so it happens only when the
        // preview is first shown. It then stays loaded while hidden, which
        // makes showing it again instant.
        Loader {
            id: previewWindowLoader

            readonly property bool wanted: backend.previewAvailable && backend.previewVisible
            // Set when PDF export or print needs the page with the preview hidden.
            property bool forced: false
            property bool editorShown: false

            function load() {
                if ((wanted || forced) && editorShown && status === Loader.Null)
                    setSource("PreviewHost.qml", { editorWindow: win });
            }

            onLoaded: {
                if (previewIntegration.pendingOutput) {
                    item.produce(previewIntegration.pendingOutput);
                    previewIntegration.pendingOutput = null;
                }
            }

            onWantedChanged: {
                load();
                Qt.callLater(previewIntegration.updateSourceLine);
            }
        }

        // Wait for the editor's first frame: creating the web view blocks the
        // GUI thread, and the editor should be up before the preview opens.
        Connections {
            target: win
            enabled: !previewWindowLoader.editorShown

            function onFrameSwapped() {
                previewWindowLoader.editorShown = true;
                Qt.callLater(previewWindowLoader.load);
            }
        }
    }

    Component.onCompleted: {
        var geometry = backend.windowGeometry();
        if (geometry.x >= 0) x = geometry.x;
        if (geometry.y >= 0) y = geometry.y;
        width = geometry.width;
        height = geometry.height;
        if (geometry.maximized) showMaximized();
    }

    Component.onDestruction: backend.saveWindowGeometry(x, y, width, height, visibility === Window.Maximized)

}
