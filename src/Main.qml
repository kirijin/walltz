// SPDX-FileCopyrightText: 2026 kirijin <avel.ronin@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import QtQuick.Effects
import QtQuick.Dialogs
import org.kde.kirigami as Kirigami
import org.walltz.processor 1.0

Kirigami.ApplicationWindow {
    id: root

    width: 720
    height: 720
    minimumWidth: 720
    minimumHeight: 600

    maximumWidth: minimumWidth

    Component.onCompleted: width = minimumWidth
    Component.onDestruction: processor.saveSessionState()

    title: i18nc("@title:window", "Walltz")

    pageStack.initialPage: Kirigami.ScrollablePage {
        id: mainPage

        title: i18n("Walltz")

        actions: [
            Kirigami.Action {
                text: i18n("Open")
                icon.name: "document-open"
                shortcut: "Ctrl+O"
                displayHint: Kirigami.DisplayHint.KeepVisible
                onTriggered: openDialog.open()
            },
            Kirigami.Action {
                text: i18n("Walltz it")
                icon.name: "document-save"
                shortcut: "Ctrl+S"
                displayHint: Kirigami.DisplayHint.KeepVisible
                enabled: dropArea.fileCount > 0
                         && widthInput.length > 0 && heightInput.length > 0
                         && !processor.busy
                onTriggered: processor.processQueue(dropArea.filePaths)
                Kirigami.Action {
                    text: i18n("Set as Desktop")
                    enabled: dropArea.fileCount === 1
                             && widthInput.length > 0 && heightInput.length > 0
                             && !processor.busy
                    onTriggered: processor.processAndSetWallpaper(dropArea.filePaths[0], 0)
                }
                Kirigami.Action {
                    text: i18n("Set as Lockscreen")
                    enabled: dropArea.fileCount === 1
                             && widthInput.length > 0 && heightInput.length > 0
                             && !processor.busy
                    onTriggered: processor.processAndSetWallpaper(dropArea.filePaths[0], 1)
                }
                Kirigami.Action {
                    text: i18n("Set as Both")
                    enabled: dropArea.fileCount === 1
                             && widthInput.length > 0 && heightInput.length > 0
                             && !processor.busy
                    onTriggered: processor.processAndSetWallpaper(dropArea.filePaths[0], 2)
                }
            },
            Kirigami.Action {
                text: i18n("Undo")
                icon.name: "edit-undo"
                shortcut: "Ctrl+Z"
                displayHint: Kirigami.DisplayHint.KeepVisible
                enabled: processor.canUndo
                onTriggered: processor.undo()
            },
            Kirigami.Action {
                text: i18n("Redo")
                icon.name: "edit-redo"
                shortcut: "Ctrl+Shift+Z"
                displayHint: Kirigami.DisplayHint.KeepVisible
                enabled: processor.canRedo
                onTriggered: processor.redo()
            },
            Kirigami.Action {
                text: i18n("Presets")
                icon.name: "bookmarks"
                displayHint: Kirigami.DisplayHint.KeepVisible
                onTriggered: presetDialog.open()
            },
            Kirigami.Action {
                text: i18n("Quit")
                icon.name: "application-exit"
                shortcut: "Ctrl+Q"
                onTriggered: Qt.quit()
            }
        ]

        Kirigami.Theme.colorSet: Kirigami.Theme.View

        Component.onCompleted: {
            processor.detectScreenSize();
            processor.loadSessionState();
        }

        ColumnLayout {
            width: parent.width
            spacing: Kirigami.Units.smallSpacing

            // === Drop area / preview ===
            Item {
                id: previewBox
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.gridUnit
                Layout.rightMargin: Kirigami.Units.gridUnit
                Layout.minimumHeight: 100

                readonly property double _ar: processor.targetWidth / Math.max(1, processor.targetHeight)
                Layout.preferredHeight: root.height * 0.40

                readonly property color _canvasColor: Kirigami.Theme.colorScheme === Kirigami.Theme.Dark
                    ? Qt.darker(Kirigami.Theme.backgroundColor, 2.5)
                    : Qt.darker(Kirigami.Theme.backgroundColor, 3.0)
                Rectangle {
                    id: dropZone
                    anchors.centerIn: parent
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowColor: Qt.rgba(0, 0, 0, 0.4)
                        shadowBlur: 16
                        shadowHorizontalOffset: 0
                        shadowVerticalOffset: 4
                        shadowOpacity: 0.7
                    }

                    readonly property double _scale: Math.min(
                        parent.width / previewBox._ar,
                        parent.height
                    )
                    width: previewBox._ar * _scale
                    height: _scale

                    radius: Kirigami.Units.cornerRadius
                    color: dropArea.containsDrag ? Kirigami.Theme.highlightColor
                          : (dropArea.fileCount === 0 ? "transparent" : previewBox._canvasColor)
                    border.color: dropArea.fileCount === 0 ? Kirigami.Theme.disabledTextColor : "transparent"
                    border.width: dropArea.fileCount === 0 ? 1 : 0
                    Behavior on color { ColorAnimation { duration: 150 } }

                    DropArea {
                        id: dropArea
                        anchors.fill: parent
                        property int fileCount: 0
                        property var filePaths: []
                        property var fileList: []  // [{path, previewUrl}]

                        onDropped: function (drop) {
                            if (drop.hasUrls && drop.urls.length > 0) {
                                addFiles(drop.urls)
                                drop.accept();
                            }
                        }
                        onEntered: function (drag) { if (drag.hasUrls) drag.accept(); }
                    }

                    Item {
                        id: previewContainer
                        anchors.fill: parent
                        visible: dropArea.fileCount > 0

                        property int _pendingRenders: 0
                        readonly property bool renderInProgress: _pendingRenders > 0
                        property string lastProcessedUrl: ""
                        property bool showOriginal: false
                        onShowOriginalChanged: {
                            if (showOriginal) {
                                if (dropArea.filePaths.length > 0) {
                                    var o = processor.originalPreview(dropArea.filePaths[0], 600)
                                    if (o.length > 0)
                                        previewA.source = o
                                }
                            } else if (lastProcessedUrl.length > 0) {
                                previewA.source = lastProcessedUrl
                            }
                        }

                        // Press-and-hold on the preview shows the unprocessed
                        // original (mobile compare convention); release returns
                        // to the edit. Zero standing UI.
                        TapHandler {
                            enabled: dropArea.fileCount > 0
                            onActiveChanged: previewContainer.showOriginal = active
                        }

                        Image {
                            id: previewA
                            anchors.fill: parent
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            asynchronous: true
                            opacity: 1.0
                        }

                        Image {
                            id: previewB
                            anchors.fill: parent
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            asynchronous: true
                            opacity: 0.0
                        }

                        // ── Braille loading indicator ──
                        Rectangle {
                            id: brailleBox
                            anchors.centerIn: parent
                            width: 80; height: 80
                            radius: 12
                            color: Qt.rgba(0, 0, 0, 0.55)
                            visible: previewContainer.renderInProgress

                            property int _idx: 0
                            readonly property var _chars: [
                                "\u280B", "\u2819", "\u2839", "\u2838", "\u283C",
                                "\u2834", "\u2826", "\u2827", "\u2807", "\u280F"
                            ]

                            Text {
                                anchors.centerIn: parent
                                text: brailleBox._chars[brailleBox._idx]
                                font.pixelSize: 28
                                font.family: "monospace"
                                color: "white"
                            }

                            Timer {
                                interval: 100; running: brailleBox.visible; repeat: true
                                onTriggered: {
                                    brailleBox._idx = (brailleBox._idx + 1) % brailleBox._chars.length
                                }
                            }
                        }

                        // ── Crossfade animation ──
                        SequentialAnimation {
                            id: fadeAnim
                            NumberAnimation { target: previewB; property: "opacity"; to: 1.0; duration: 200 }
                            ScriptAction {
                                script: {
                                    previewA.source = previewB.source;
                                    previewB.opacity = 0.0;
                                    previewB.source = "";
                                }
                            }
                        }
                    }

                    Item {
                        anchors.centerIn: parent
                        visible: dropArea.fileCount === 0 && !dropArea.containsDrag

                        readonly property var _frames: [
                            "⠋", "⠙", "⠹", "⠸", "⠼",
                            "⠴", "⠦", "⠧", "⠇", "⠏"
                        ]
                        property int _frame: 0

                        Timer {
                            interval: 100; repeat: true
                            running: parent.visible
                            onTriggered: {
                                parent._frame = (parent._frame + 1) % parent._frames.length
                            }
                        }

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: Kirigami.Units.smallSpacing

                            Controls.Label {
                                Layout.alignment: Qt.AlignHCenter
                                text: parent.parent._frames[parent.parent._frame]
                                font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 2
                                color: Kirigami.Theme.disabledTextColor
                            }
                            Controls.Label {
                                Layout.alignment: Qt.AlignHCenter
                                text: i18n("Drop image(s) here")
                                color: Kirigami.Theme.disabledTextColor
                            }
                        }
                    }

                    Controls.Label {
                        id: moreFilesLabel
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Kirigami.Units.smallSpacing
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: dropArea.fileCount > 1
                        text: i18n("+ %1 more files", dropArea.fileCount - 1)
                        color: Kirigami.Theme.disabledTextColor
                    }

                    // Processing overlay
                    Rectangle {
                        anchors.fill: parent
                        visible: processor.busy
                        color: Qt.rgba(0, 0, 0, 0.55)
                        radius: parent.radius
                        z: 10

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: Kirigami.Units.smallSpacing

                            Kirigami.Heading {
                                text: i18n("Processing\u2026")
                                color: "white"
                                Layout.alignment: Qt.AlignHCenter
                            }

                            Controls.ProgressBar {
                                // Determinate when a real queue is running (H6),
                                // indeterminate only as a fallback.
                                indeterminate: processor.queueSize === 0
                                from: 0
                                to: processor.queueSize
                                value: processor.queueProgress
                                Layout.fillWidth: true
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 11
                            }
                        }
                    }
                }
            }

            // === Output (merged resolution + aspect) ===
            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Controls.Label {
                    text: i18n("Output")
                    color: Kirigami.Theme.textColor
                }

                // Braille processing indicator
                Controls.Label {
                    id: processingIndicator
                    visible: processor.busy
                    text: "⢸"
                    font.pixelSize: Kirigami.Theme.defaultFont.pixelSize
                    Layout.alignment: Qt.AlignVCenter
                    Timer {
                        interval: 80
                        running: processor.busy
                        repeat: true
                        property int frame: 0
                        readonly property var frames: [
                            "⢸", "⢹", "⢺", "⢻",
                            "⢼", "⢽", "⢾", "⢿"
                        ]
                        onTriggered: {
                            frame = (frame + 1) % frames.length;
                            parent.text = frames[frame];
                        }
                    }
                }

                Controls.TextField {
                    id: widthInput
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 4
                    inputMethodHints: Qt.ImhDigitsOnly
                    placeholderText: i18n("Width")
                    text: processor.targetWidth
                    validator: IntValidator { bottom: 1; top: 14999 }
                    onTextChanged: {
                        var v = parseInt(text);
                        if (!isNaN(v) && v > 0) processor.targetWidth = v;
                    }
                }
                Controls.Label { text: "×"; color: Kirigami.Theme.disabledTextColor }
                Controls.TextField {
                    id: heightInput
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 4
                    inputMethodHints: Qt.ImhDigitsOnly
                    placeholderText: i18n("Height")
                    text: processor.targetHeight
                    validator: IntValidator { bottom: 1; top: 14999 }
                    onTextChanged: {
                        var v = parseInt(text);
                        if (!isNaN(v) && v > 0) processor.targetHeight = v;
                    }
                }

                Controls.ToolButton {
                    id: swapBtn
                    display: Controls.AbstractButton.IconOnly
                    contentItem: ThemedIcon { source: "qrc:/icons/swap.svg" }
                    hoverEnabled: true
                    Controls.ToolTip.text: i18n("Swap width and height")
                    Controls.ToolTip.visible: swapBtn.hovered
                    Controls.ToolTip.delay: 400
                    Accessible.name: i18n("Swap width and height")
                    onClicked: {
                        processor.aspectMode = 0;  // disable auto-recalc before swap
                        var tmp = processor.targetWidth;
                        processor.targetWidth = processor.targetHeight;
                        processor.targetHeight = tmp;
                    }
                }

                // Aspect ratios — a choice, not a keypad (single source of
                // truth for the values stays in the processor).
                Controls.ComboBox {
                    id: aspectBox
                    Layout.preferredWidth: 116
                    textRole: "label"
                    model: [
                        { label: i18n("Free"), mode: 0 },
                        { label: "1:1", mode: 1 },
                        { label: "4:3", mode: 2 },
                        { label: "16:10", mode: 4 },
                        { label: "16:9", mode: 3 },
                        { label: "21:9", mode: 5 },
                        { label: "32:9", mode: 6 }
                    ]
                    currentIndex: {
                        for (var i = 0; i < model.length; ++i)
                            if (model[i].mode === processor.aspectMode) return i;
                        return 0;
                    }
                    onActivated: function (index) { processor.aspectMode = model[index].mode }
                    Accessible.name: i18n("Aspect ratio")
                }

                Controls.ToolButton {
                    id: resetResBtn
                    text: i18n("Detect")
                    display: Controls.AbstractButton.IconOnly
                    contentItem: ThemedIcon { source: "qrc:/icons/reset-resolution.svg" }
                    hoverEnabled: true
                    Controls.ToolTip.text: i18n("Reset to screen resolution (%1\u00D7%2)",
                                       processor.screenWidth, processor.screenHeight)
                    Controls.ToolTip.visible: resetResBtn.hovered
                    Accessible.name: i18n("Reset to screen resolution")
                    onClicked: {
                        processor.aspectMode = 0;
                        processor.detectScreenSize();
                    }
                }
                Controls.ToolButton {
                    id: resetEffectsBtn
                    text: i18n("Effects")
                    display: Controls.AbstractButton.IconOnly
                    contentItem: ThemedIcon { source: "qrc:/icons/reset-effects.svg" }
                    hoverEnabled: true
                    Controls.ToolTip.text: i18n("Reset all effects")
                    Controls.ToolTip.visible: resetEffectsBtn.hovered
                    Controls.ToolTip.delay: 400
                    Accessible.name: i18n("Reset all effects")
                    onClicked: {
                        processor.vignetteStrength = 0.0
                        processor.grainStrength = 0.0
                        processor.blurRadius = processor.defaultBlurRadius()
                        processor.saturationFactor = processor.defaultSaturation()
                        processor.bgZoom = processor.defaultBgZoom()
                        processor.bgBlurAngle = processor.defaultBgBlurAngle()
                        processor.gradientAngle = processor.defaultGradientAngle()
                        processor.caStrength = 0.0
                        processor.fgZoom = processor.defaultFgZoom()
                        processor.pipZoom = processor.defaultPipZoom()
                        processor.photoFrameWidth = processor.defaultPhotoFrameWidth()
                        processor.photoFrame = false
                        previewDebounce.restart()
                    }
                }
            }

            // ── Single column: Background and Refine groups ──
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing

                CollapsibleSection {
                    title: i18n("Background")
                    expanded: true
                    Layout.fillWidth: true

            // ── Mode toggle (always visible) ──
            Controls.ButtonGroup { id: modeGroup }

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Layout.bottomMargin: Kirigami.Units.smallSpacing

                Controls.Button {
                    text: i18n("Blur")
                    checkable: true
                    Layout.fillWidth: true
                    highlighted: checked
                    checked: processor.blurMode
                    onClicked: {
                        processor.blurMode = true
                        processor.bgPatternEnabled = false
                    }
                    Controls.ButtonGroup.group: modeGroup
                }
                Controls.Button {
                    text: i18n("Colour")
                    checkable: true
                    Layout.fillWidth: true
                    highlighted: checked
                    checked: !processor.blurMode && !processor.bgPatternEnabled
                    onClicked: {
                        processor.blurMode = false
                        processor.bgPatternEnabled = false
                    }
                    Controls.ButtonGroup.group: modeGroup
                }
                Controls.Button {
                    text: i18n("Pattern")
                    checkable: true
                    Layout.fillWidth: true
                    highlighted: checked
                    checked: !processor.blurMode && processor.bgPatternEnabled
                    onClicked: {
                        processor.blurMode = false
                        processor.bgPatternEnabled = true
                    }
                    Controls.ButtonGroup.group: modeGroup
                }
            }

            // ── Blur preset thumbnails (visible when Blur mode active) ──
            // Live preset browser: each tile is the current image rendered
            // with that preset (recognition over recall). Disk-cached per
            // (source, preset); rebinds on every new drop via filePaths.
            GridLayout {
                visible: processor.blurMode
                Layout.fillWidth: true
                columns: 8
                columnSpacing: Kirigami.Units.smallSpacing
                rowSpacing: Kirigami.Units.smallSpacing
                Layout.bottomMargin: Kirigami.Units.smallSpacing

                Repeater {
                    model: processor.blurPresetNames

                    PatternTile {
                        required property int index
                        required property string modelData

                        Layout.fillWidth: true
                        Layout.preferredHeight: 64
                        tileName: modelData
                        thumbSize: 64
                        thumbSource: dropArea.filePaths.length > 0
                                     ? processor.blurPresetThumbnail(
                                           dropArea.filePaths[0], index, 64)
                                     : ""
                        selected: processor.blurPresetIndex === index
                        onTileClicked: {
                            processor.blurPresetIndex = index
                            previewDebounce.restart()
                        }
                    }
                }
            }

            // ── Colour controls (outside accordion, above sliders) ──
            Controls.ButtonGroup { id: fillGroup }

            // Style toggle: Solid / Gradient / Auto
            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                visible: !processor.blurMode
                Layout.bottomMargin: Kirigami.Units.smallSpacing

                Controls.Button {
                    text: i18n("Solid")
                    checkable: true
                    Layout.fillWidth: true
                    highlighted: checked
                    checked: processor.bgGradientStyle === 0
                    onClicked: processor.bgGradientStyle = 0
                    Controls.ButtonGroup.group: fillGroup
                }
                Controls.Button {
                    text: i18n("Gradient")
                    checkable: true
                    Layout.fillWidth: true
                    highlighted: checked
                    checked: processor.bgGradientStyle === 1
                    onClicked: processor.bgGradientStyle = 1
                    Controls.ButtonGroup.group: fillGroup
                }
                Controls.Button {
                    text: i18n("Mood")
                    checkable: true
                    Layout.fillWidth: true
                    highlighted: checked
                    checked: processor.bgGradientStyle === 2
                    onClicked: processor.bgGradientStyle = 2
                    Controls.ButtonGroup.group: fillGroup
                }
            }

            // Solid colour picker
            RowLayout {
                visible: !processor.blurMode && processor.bgGradientStyle === 0
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Layout.bottomMargin: Kirigami.Units.smallSpacing

                // Auto — star indicator
                Rectangle {
                    id: autoColorRect
                    implicitWidth: 28; implicitHeight: 28
                    radius: 4
                    border.width: processor.autoColor ? 2 : 1
                    border.color: processor.autoColor
                                   ? Kirigami.Theme.highlightColor
                                   : Kirigami.Theme.disabledTextColor
                    color: processor.autoColor && dropArea.fileCount > 0
                           ? processor.backgroundColor
                           : "transparent"

                    Controls.Label {
                        anchors.centerIn: parent
                        text: "\u2605"
                        font.pixelSize: Kirigami.Theme.defaultFont.pixelSize
                        color: autoColorRect.border.color
                    }

                    Controls.Button {
                        anchors.fill: parent
                        opacity: 0
                        onClicked: processor.autoColor = true
                    }
                }

                // Visual spacer
                Item {
                    implicitWidth: Kirigami.Units.smallSpacing
                    implicitHeight: 1
                }

                // Preset swatches
                Repeater {
                    model: [
                        "#d4c5a9","#b8b8c8","#a3c4a8",
                        "#a8c5d4","#c9b8b8","#b8b8d4","#888888","#555555","#333333"
                    ]

                    Rectangle {
                        required property string modelData

                        implicitWidth: 28; implicitHeight: 28
                        radius: 4
                        border.width: (!processor.autoColor
                                       && processor.backgroundColor.toString().toUpperCase() === modelData.toUpperCase())
                                      ? 2 : 1
                        border.color: (!processor.autoColor
                                       && processor.backgroundColor.toString().toUpperCase() === modelData.toUpperCase())
                                      ? Kirigami.Theme.highlightColor
                                      : Kirigami.Theme.textColor
                        color: modelData

                        Controls.Button {
                            anchors.fill: parent
                            opacity: 0
                            onClicked: {
                                processor.autoColor = false
                                processor.backgroundColor = modelData
                            }
                        }
                    }
                }

                // More button
                Controls.ToolButton {
                    text: "+"
                    implicitWidth: 28; implicitHeight: 28
                    font.bold: true
                    onClicked: colorDialog.open()
                    Controls.ToolTip.text: i18n("More colors\u2026")
                    Controls.ToolTip.visible: hovered
                    Controls.ToolTip.delay: 400
                }
            }

            // Gradient preset picker (Gradient mode) — 6-col grid, fills width
            GridLayout {
                id: gradientGrid
                visible: !processor.blurMode && processor.bgGradientStyle === 1
                Layout.fillWidth: true
                columns: 6
                columnSpacing: Kirigami.Units.smallSpacing
                rowSpacing: Kirigami.Units.smallSpacing
                Layout.bottomMargin: Kirigami.Units.smallSpacing

                Repeater {
                    model: processor.gradientPresetCount()

                    Rectangle {
                        id: presetDelegate
                        required property int index

                        Layout.fillWidth: true
                        Layout.preferredWidth: 56
                        Layout.preferredHeight: 40
                        radius: Kirigami.Units.cornerRadius
                        border.width: processor.bgGradientPreset === index ? 2 : 1
                        border.color: processor.bgGradientPreset === index
                                       ? Kirigami.Theme.highlightColor
                                       : Kirigami.Theme.textColor

                        gradient: Gradient {
                            GradientStop { position: 0.0; color: processor.gradientPresetColor1(presetDelegate.index) }
                            GradientStop { position: 1.0; color: processor.gradientPresetColor2(presetDelegate.index) }
                        }

                        Controls.Button {
                            anchors.fill: parent
                            opacity: 0
                            onClicked: processor.bgGradientPreset = index
                        }

                        Controls.Label {
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottomMargin: 2
                            text: String(presetDelegate.index + 1)
                            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                            color: Kirigami.Theme.textColor
                            style: Text.Outline
                            styleColor: Kirigami.Theme.backgroundColor
                        }
                    }
                }
            }

            // Mood palette V1 (Auto mode)
            Controls.ButtonGroup { id: moodGroup }

            RowLayout {
                visible: !processor.blurMode && processor.bgGradientStyle === 2
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: 6
                    delegate: Controls.Button {
                        text: processor.moodName(index)
                        checkable: true
                        implicitWidth: Kirigami.Units.gridUnit * 7
                        highlighted: checked
                        Controls.ButtonGroup.group: moodGroup
                        checked: !processor.useV2 && processor.autoMood === index
                        onClicked: {
                            if (processor.autoMood === index && !processor.useV2)
                                return
                            processor.autoMood = index
                            processor.useV2 = false
                            previewDebounce.restart()
                        }
                        Layout.fillWidth: true
                    }
                }
            }

            // Mood palette V2 (Auto mode)
            RowLayout {
                visible: !processor.blurMode && processor.bgGradientStyle === 2
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Layout.bottomMargin: Kirigami.Units.smallSpacing

                Repeater {
                    model: 6
                    delegate: Controls.Button {
                        text: processor.moodNameV2(index)
                        checkable: true
                        implicitWidth: Kirigami.Units.gridUnit * 7
                        highlighted: checked
                        checked: processor.useV2 && processor.autoMood === index
                        onClicked: {
                            if (processor.autoMood === index && processor.useV2)
                                return
                            processor.autoMood = index
                            processor.useV2 = true
                            previewDebounce.restart()
                        }
                        Layout.fillWidth: true
                    }
                }
            }

            // ── Pattern controls (visible when Pattern mode is active) ──
            // Visibility is !processor.blurMode && processor.bgPatternEnabled
            ColumnLayout {
                id: patternControls
                visible: !processor.blurMode && processor.bgPatternEnabled
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                property int patternCatIndex: 0

                // Category tabs — 2 rows of 4
                Controls.ButtonGroup { id: patternCatGroup }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 4
                    rowSpacing: Kirigami.Units.smallSpacing
                    columnSpacing: Kirigami.Units.smallSpacing
                    Layout.bottomMargin: Kirigami.Units.smallSpacing

                    Repeater {
                        model: 8  // geometric + tiled + 6 motif categories

                        Controls.Button {
                            required property int index

                            text: {
                                if (index === 0) return i18n("Geometric")
                                if (index === 1) return i18n("Tiled")
                                return processor.motifCategoryName(index - 2)
                            }
                            checkable: true
                            highlighted: checked
                            Layout.fillWidth: true
                            Controls.ButtonGroup.group: patternCatGroup
                            checked: {
                                if (index === 0)
                                    return patternControls.patternCatIndex === 0
                                return patternControls.patternCatIndex === index
                            }
                            onClicked: {
                                patternControls.patternCatIndex = index
                            }
                        }
                    }
                }

                // Pattern grid + Mix mode header
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    Layout.leftMargin: Kirigami.Units.smallSpacing
                    Layout.rightMargin: Kirigami.Units.smallSpacing

                    // Pattern-mode toggle row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing
                        Layout.bottomMargin: Kirigami.Units.smallSpacing

                        Controls.Switch {
                            id: tiltSwitch
                            text: i18n("Tilt")
                            checked: processor.bgPatternRandomRotate
                            onCheckedChanged: {
                                processor.bgPatternRandomRotate = checked
                                previewDebounce.restart()
                            }
                        }

                        Controls.Switch {
                            id: organicSwitch
                            text: i18n("Organic")
                            checked: processor.bgPatternJitter
                            onCheckedChanged: {
                                processor.bgPatternJitter = checked
                                previewDebounce.restart()
                            }
                        }

                        Controls.Switch {
                            id: mixSwitch
                            text: i18n("Mix")
                            checked: processor.bgPatternMixEnabled
                            onCheckedChanged: {
                                processor.bgPatternMixEnabled = checked
                                previewDebounce.restart()
                            }
                        }
                        Controls.Label {
                            text: i18n("(%1 selected)", processor.mixMotifCount)
                            visible: mixSwitch.checked
                            color: Kirigami.Theme.disabledTextColor
                            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                        }
                    }

                    Flickable {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 188  // 3 rows of 52px tiles + margins
                        contentHeight: patternGrid.height
                        clip: true
                        flickableDirection: Flickable.VerticalFlick

                        Grid {
                            id: patternGrid
                            spacing: Kirigami.Units.smallSpacing
                            columns: Math.max(1, Math.floor(parent.width / (52 + Kirigami.Units.smallSpacing)))
                            anchors.horizontalCenter: parent.horizontalCenter

                            // SVG geometric primitives (catIndex === 0)
                            Repeater {
                                id: svgGeoRepeater
                                model: patternControls.patternCatIndex === 0
                                       ? processor.svgGeoPatternCount() : 0

                                delegate: PatternTile {
                                    required property int index

                                    typeIdx: processor.svgGeoOffset() + index
                                    thumbSource: processor.svgGeoPatternThumbnail(index, 48)
                                    selected: processor.bgPatternType === typeIdx
                                    mixMode: mixSwitch.checked
                                    mixSelected: processor.bgPatternMixMotifs.indexOf(typeIdx) >= 0
                                    onTileClicked: {
                                        if (mixSwitch.checked) {
                                            processor.toggleMixMotif(typeIdx)
                                        } else {
                                            processor.bgPatternType = typeIdx
                                        }
                                        previewDebounce.restart()
                                    }
                                }
                            }

                            // Tiled patterns (catIndex === 1 — old geometric)
                            Repeater {
                                id: tiledRepeater
                                model: patternControls.patternCatIndex === 1
                                       ? processor.geometricPatternCount() : 0

                                delegate: PatternTile {
                                    required property int index

                                    typeIdx: index
                                    thumbSource: processor.geometricPatternThumbnail(index, 48)
                                    selected: processor.bgPatternType === index
                                    mixMode: mixSwitch.checked
                                    mixSelected: processor.bgPatternMixMotifs.indexOf(index) >= 0
                                    onTileClicked: {
                                        if (mixSwitch.checked) {
                                            processor.toggleMixMotif(index)
                                        } else {
                                            processor.bgPatternType = index
                                        }
                                        previewDebounce.restart()
                                    }
                                }
                            }

                            // Motif patterns (catIndex >= 2)
                            Repeater {
                                id: motifRepeater

                                model: patternControls.patternCatIndex >= 2
                                       ? (function() {
                                           var cat = patternControls.patternCatIndex - 2
                                           var result = []
                                           for (var i = 0; i < processor.motifPatternCount(); i++) {
                                               if (processor.motifPatternCategory(i) === cat)
                                                   result.push(i)
                                           }
                                           return result
                                       })() : []

                                delegate: PatternTile {
                                    required property int modelData

                                    typeIdx: processor.motifOffset() + modelData
                                    thumbSource: processor.motifPatternThumbnail(modelData, 48)
                                    selected: processor.bgPatternType === (processor.motifOffset() + modelData)
                                    mixMode: mixSwitch.checked
                                    mixSelected: processor.bgPatternMixMotifs.indexOf(processor.motifOffset() + modelData) >= 0
                                    onTileClicked: {
                                        var typeIdx = processor.motifOffset() + modelData
                                        if (mixSwitch.checked) {
                                            processor.toggleMixMotif(typeIdx)
                                        } else {
                                            processor.bgPatternType = typeIdx
                                        }
                                        previewDebounce.restart()
                                    }
                                }
                            }
                        }
                    }
                }


            }

            }  // end of Background group

            CollapsibleSection {
                title: i18n("Refine")
                expanded: true
                Layout.fillWidth: true

                // F, justified: two slider rows per line, tracks flex to fill —
                // no dead space, values right-aligned at the cell edge.
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: Kirigami.Units.largeSpacing
                    rowSpacing: Kirigami.Units.smallSpacing

                    SliderRow {
                        iconSource: "qrc:/icons/blur.svg"
                        resetLabel: i18n("Reset Blur")
                        resetValue: processor.defaultBlurRadius()
                        from: 0; to: 120; stepSize: 1
                        value: processor.blurRadius
                        displayText: processor.blurRadius === 0
                                      ? i18n("Auto")
                                      : i18n("%1 px", processor.blurRadius)
                        onUserMoved: processor.blurRadius = value
                    }

                    SliderRow {
                        iconSource: "qrc:/icons/saturation.svg"
                        resetLabel: i18n("Reset Saturation")
                        resetValue: processor.defaultSaturation() * 10
                        from: 0; to: 30; stepSize: 1
                        value: Math.round(processor.saturationFactor * 10)
                        displayText: i18n("%1×", processor.saturationFactor.toFixed(1))
                        onUserMoved: processor.saturationFactor = value / 10.0
                    }

                    SliderRow {
                        iconSource: "qrc:/icons/rotation.svg"
                        resetLabel: i18n("Reset Rotation")
                        resetValue: processor.defaultBgBlurAngle()
                        from: 0; to: 360; stepSize: 1
                        value: processor.bgBlurAngle
                        displayText: i18n("%1°", processor.bgBlurAngle)
                        onUserMoved: processor.bgBlurAngle = value
                    }

                    // Background zoom (blur-mode background only)
                    SliderRow {
                        visible: processor.blurMode
                        iconSource: "qrc:/icons/zoom.svg"
                        resetLabel: i18n("Reset Background Zoom")
                        resetValue: processor.defaultBgZoom() * 10
                        from: 5; to: 30; stepSize: 1
                        value: Math.round(processor.bgZoom * 10)
                        displayText: i18n("%1%", Math.round(processor.bgZoom * 100))
                        onUserMoved: processor.bgZoom = value / 10.0
                    }

                    // Foreground zoom (rect-scaling, whole picture incl. frame)
                    SliderRow {
                        iconSource: "qrc:/icons/zoom-center.svg"
                        resetLabel: i18n("Reset Picture Zoom")
                        resetValue: processor.defaultFgZoom()
                        from: processor.fgZoomMin; to: processor.fgZoomMax; stepSize: 0.01
                        value: processor.fgZoom
                        displayText: i18n("%1%", Math.round(processor.fgZoom * 100))
                        onUserMoved: {
                            processor.fgZoom = value
                            previewDebounce.restart()
                        }
                    }

                    // PiP zoom (content magnify inside fixed rect, margins stay put)
                    SliderRow {
                        iconSource: "qrc:/icons/pip.svg"
                        resetLabel: i18n("Reset PiP Zoom")
                        resetValue: processor.defaultPipZoom()
                        from: 1.0; to: 4.0; stepSize: 0.05
                        value: processor.pipZoom
                        displayText: i18n("%1%", Math.round(processor.pipZoom * 100))
                        onUserMoved: {
                            processor.pipZoom = value
                            previewDebounce.restart()
                        }
                    }

                    SliderRow {
                        iconSource: "qrc:/icons/vignette.svg"
                        resetLabel: i18n("Reset Vignette")
                        resetValue: 0.0
                        from: 0; to: 1.0; stepSize: 0.05
                        value: processor.vignetteStrength
                        displayText: i18n("%1%", Math.round(processor.vignetteStrength * 100))
                        onUserMoved: {
                            processor.vignetteStrength = value
                            previewDebounce.restart()
                        }
                    }

                    SliderRow {
                        iconSource: "qrc:/icons/grain.svg"
                        resetLabel: i18n("Reset Grain")
                        resetValue: 0.0
                        from: 0; to: 1.0; stepSize: 0.05
                        value: processor.grainStrength
                        displayText: i18n("%1%", Math.round(processor.grainStrength * 100))
                        onUserMoved: {
                            processor.grainStrength = value
                            previewDebounce.restart()
                        }
                    }

                    SliderRow {
                        iconSource: "qrc:/icons/chromatic-aberration.svg"
                        resetLabel: i18n("Reset Chromatic Aberration")
                        resetValue: 0.0
                        from: 0; to: 1.0; stepSize: 0.05
                        value: processor.caStrength
                        displayText: i18n("%1%", Math.round(processor.caStrength * 100))
                        onUserMoved: {
                            processor.caStrength = value
                            previewDebounce.restart()
                        }
                    }

                    SliderRow {
                        iconSource: "qrc:/icons/frame.svg"
                        resetLabel: i18n("Reset Photo Frame")
                        resetAction: function () {
                            processor.photoFrameWidth = 5
                            processor.photoFrame = true
                        }
                        from: 0; to: 25; stepSize: 1
                        value: processor.photoFrameWidth
                        displayText: processor.photoFrameWidth === 0
                                      ? i18n("Off")
                                      : i18n("%1%", processor.photoFrameWidth)
                        onUserMoved: {
                            processor.photoFrameWidth = value
                            processor.photoFrame = value > 0
                            previewDebounce.restart()
                        }
                    }

                    // Gradient Angle
                    SliderRow {
                        visible: !processor.blurMode && processor.bgGradientStyle > 0
                        iconSource: "qrc:/icons/angle.svg"
                        resetLabel: i18n("Reset Angle")
                        resetValue: processor.defaultGradientAngle()
                        from: 0; to: 360; stepSize: 1
                        value: processor.gradientAngle
                        displayText: i18n("%1°", processor.gradientAngle)
                        onUserMoved: processor.gradientAngle = value
                    }

                    // Pattern Scale
                    SliderRow {
                        visible: !processor.blurMode && processor.bgPatternEnabled
                        iconSource: "qrc:/icons/zoom.svg"
                        resetLabel: i18n("Reset Scale")
                        resetValue: 10
                        from: 3; to: 30; stepSize: 1
                        value: Math.round(processor.bgPatternScale * 10)
                        displayText: i18n("%1%", Math.round(processor.bgPatternScale * 100))
                        onUserMoved: {
                            processor.bgPatternScale = value / 10.0
                            previewDebounce.restart()
                        }
                    }

                    // Pattern Spacing
                    SliderRow {
                        visible: !processor.blurMode && processor.bgPatternEnabled && patternControls.patternCatIndex !== 1
                        iconSource: "qrc:/icons/zoom.svg"
                        resetLabel: i18n("Reset Spacing")
                        resetValue: 0.0
                        from: 0; to: 20; stepSize: 1
                        value: Math.round(processor.bgPatternSpacing * 10)
                        displayText: i18n("%1% gap", Math.round(processor.bgPatternSpacing * 100))
                        onUserMoved: {
                            processor.bgPatternSpacing = value / 10.0
                            previewDebounce.restart()
                        }
                    }
                }
            }  // end of Refine group
        }  // end of single column

            // ── File list ──
            Controls.Label {
                visible: dropArea.fileCount > 1
                text: i18n("Files to process:")
                color: Kirigami.Theme.disabledTextColor
            }
            ListView {
                id: previewList
                visible: dropArea.fileCount > 1
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(count * 40, 120)
                model: []
                delegate: RowLayout {
                    id: fileDelegate
                    width: parent ? parent.width : 0
                    spacing: Kirigami.Units.smallSpacing

                    required property var modelData

                    Image {
                        source: modelData ? modelData.previewUrl : ""
                        sourceSize.width: 32; sourceSize.height: 32
                        fillMode: Image.PreserveAspectFit
                        Layout.preferredWidth: 32; Layout.preferredHeight: 32
                        visible: status === Image.Ready
                    }
                    Controls.Label {
                        text: modelData ? modelData.path.toString().split("/").pop() : ""
                        elide: Text.ElideMiddle
                        Layout.fillWidth: true
                    }
                }
            }

            // === Status / InlineMessage ===
            Kirigami.InlineMessage {
                id: statusMessage
                Layout.fillWidth: true
                showCloseButton: true
                visible: false
            }
        }
    }

    // Open dialog — feeds the same pipeline as drag-and-drop.
    FileDialog {
        id: openDialog
        title: i18n("Open image")
        nameFilters: [i18n("Images (*.png *.jpg *.jpeg *.webp *.bmp)")]
        fileMode: FileDialog.OpenFiles
        onAccepted: addFiles(selectedFiles)
    }

    // Color dialog
    Kirigami.Dialog {
        id: colorDialog
        title: i18n("Pick background color")
        preferredWidth: Kirigami.Units.gridUnit * 18
        standardButtons: Kirigami.Dialog.Ok | Kirigami.Dialog.Cancel

        GridLayout {
            columns: 8
            columnSpacing: 4; rowSpacing: 4
            property var colors: [
                "#ffffff","#f5f0eb","#e8e0d8","#d4c9be","#b8ada0","#8a8078","#5a5048","#3a3028",
                "#e0d8d0","#d0c8d4","#d0d4c8","#c8d4d8","#d4c8c8","#c8c8d4","#a0a098","#686868",
                "#f0e8dc","#dcd0c4","#c8c0b4","#b8b098","#a8a898","#989888","#787870","#585850"
            ]
            Repeater {
                model: parent.colors
                Rectangle {
                    width: 32; height: 32; radius: 4
                    border.width: 1; border.color: Kirigami.Theme.textColor
                    color: modelData
                    Controls.Button {
                        anchors.fill: parent; opacity: 0
                        onClicked: {
                            processor.autoColor = false;
                            processor.backgroundColor = modelData;
                        }
                    }
                }
            }
        }
    }

    // Presets dialog (F2 — named parameter presets)
    Kirigami.Dialog {
        id: presetDialog
        title: i18n("Parameter presets")
        preferredWidth: Kirigami.Units.gridUnit * 20

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Controls.TextField {
                id: presetNameField
                Layout.fillWidth: true
                placeholderText: i18n("New preset name")
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Controls.Button {
                    text: i18n("Save current")
                    Layout.fillWidth: true
                    onClicked: {
                        var n = presetNameField.text.trim()
                        if (n.length > 0) {
                            processor.saveParamPreset(n)
                            presetNameField.text = ""
                        }
                    }
                }
                Controls.Button {
                    text: i18n("Delete selected")
                    Layout.fillWidth: true
                    enabled: presetList.currentIndex >= 0
                    onClicked: {
                        if (presetList.currentIndex >= 0)
                            presetDeleteConfirm.open()
                    }
                }
            }

            ListView {
                id: presetList
                Layout.fillWidth: true
                Layout.preferredHeight: 160
                clip: true
                model: processor.paramPresetNames

                delegate: Controls.ItemDelegate {
                    required property string modelData
                    width: presetList.width
                    text: modelData
                    highlighted: presetList.currentIndex === index
                    onClicked: {
                        presetList.currentIndex = index
                        processor.applyParamPreset(modelData)
                    }
                }
            }
        }
    }

    // Destructive confirm: deleting a preset is irreversible (QSettings key).
    Kirigami.PromptDialog {
        id: presetDeleteConfirm
        title: i18n("Delete preset")
        subtitle: presetList.currentIndex >= 0
                  ? i18n("Delete preset %1? This cannot be undone.",
                         presetList.model[presetList.currentIndex])
                  : ""
        standardButtons: Kirigami.Dialog.Ok | Kirigami.Dialog.Cancel
        onAccepted: if (presetList.currentIndex >= 0)
                        processor.deleteParamPreset(presetList.model[presetList.currentIndex])
    }

    // Processor
    WallpaperProcessor {
        id: processor

        onStatusMessageChanged: {
            if (processor.statusMessage.length > 0) {
                statusMessage.type = Kirigami.MessageType.Information;
                statusMessage.text = processor.statusMessage;
                statusMessage.visible = true;
                statusMessageTimer.restart();
            }
        }
        onErrorOccurred: function (msg) {
            statusMessage.type = Kirigami.MessageType.Error;
            statusMessage.text = msg;
            statusMessage.visible = true;
            statusMessageTimer.stop();  // persist errors
        }
        onProcessingFinished: {
            if (processor.outputPath.length > 0) {
                crossfadePreview("file://" + processor.outputPath);
            }
            statusMessage.type = Kirigami.MessageType.Positive;
            // Name the output — silent overwrites must at least be visible.
            statusMessage.text = processor.outputPath.length > 0
                                 ? i18n("Saved %1", processor.outputPath)
                                 : i18n("Done");
            statusMessage.visible = true;
            statusMessageTimer.restart();
        }
    }

    // Status auto-hide timer
    Timer {
        id: statusMessageTimer
        interval: 4000
        onTriggered: statusMessage.visible = false
    }

    // Shared input path: drop events and the Open dialog both land here.
    // Commits the pre-tweak baseline so the first undo returns here.
    function addFiles(urls) {
        processor.commitUndo();
        var entries = [];
        var paths = [];
        for (var i = 0; i < urls.length; ++i) {
            var urlStr = urls[i].toString();
            if (urlStr.startsWith("file://"))
                urlStr = decodeURIComponent(urlStr.substring(7));
            if (urlStr.length > 0) {
                paths.push(urlStr);
                var pv = processor.generatePreview(urlStr);
                entries.push({path: urlStr, previewUrl: pv});
            }
        }
        dropArea.fileList = entries;
        dropArea.filePaths = paths;
        dropArea.fileCount = paths.length;
        if (paths.length > 0)
            previewContainer._pendingRenders = paths.length;
        previewList.model = dropArea.fileList;
        if (paths.length > 0)
            previewA.source = dropArea.fileList[0].previewUrl;
    }

    function refreshPreviews() {
        var list = dropArea.fileList;
        if (list.length === 0) return;
        processor.commitUndo();
        previewContainer._pendingRenders = list.length;
        // Live pane: only the displayed (first) image renders on the fast path —
        // strip thumbnails for files 2..N follow on a lower-priority pass, so a
        // tweak never schedules N-1 extra renders before the visible one lands.
        var cacheBust = "?t=" + Date.now();
        var firstUrl = processor.generatePreview(list[0].path);
        if (firstUrl.length > 0)
            crossfadePreview(firstUrl + cacheBust);
        if (list.length > 1)
            stripRefreshTimer.restart();
    }

    // Lower-priority pass: refreshes the file-strip thumbnails after the live
    // pane has landed its render. Never touches the visible preview.
    Timer {
        id: stripRefreshTimer
        interval: 400
        onTriggered: {
            var list = dropArea.fileList;
            if (list.length < 2) return;
            var cacheBust = "?t=" + Date.now();
            var entries = [{path: list[0].path, previewUrl: previewA.source.toString()}];
            for (var i = 1; i < list.length; ++i) {
                if (list[i].path) {
                    var url = processor.generatePreview(list[i].path);
                    if (url.length > 0)
                        url += cacheBust;
                    entries.push({path: list[i].path, previewUrl: url});
                }
            }
            dropArea.fileList = entries;
            previewList.model = dropArea.fileList;
        }
    }

    // Live preview update on tweak changes (debounced)
    Timer {
        id: previewDebounce
        interval: 300
        repeat: false
        onTriggered: refreshPreviews()
    }

    function crossfadePreview(newUrl) {
        // Record the processed target so press-and-hold compare can restore it.
        previewContainer.lastProcessedUrl = newUrl
        if (!previewA.source.toString() || previewA.source.toString() === "") {
            previewA.source = newUrl;
            previewA.opacity = 1.0;
            return;
        }
        // Strip cache-bust for URL comparison — same path = same file
        var oldUrl = previewA.source.toString().replace(/\?t=\d+$/, "");
        var cleanNewUrl = newUrl.replace(/\?t=\d+$/, "");
        if (oldUrl === cleanNewUrl) {
            // Touch source to force QML image cache refresh
            previewA.source = "";
            previewA.source = newUrl;
            return;
        }
        fadeAnim.stop();
        previewA.opacity = 1.0;
        previewB.opacity = 0.0;
        previewB.source = "";
        previewB.source = newUrl;
        fadeAnim.start();
    }

    Connections {
        target: processor
        function onPreviewReady(sourcePath, previewUrl) {
            // Update the matching entry in fileList
            var list = dropArea.fileList
            for (var i = 0; i < list.length; ++i) {
                if (list[i].path === sourcePath) {
                    list[i].previewUrl = previewUrl
                    break
                }
            }
            dropArea.fileList = list
            if (--previewContainer._pendingRenders < 0)
                previewContainer._pendingRenders = 0
            // If this is the first image's preview, crossfade immediately
            if (dropArea.fileList.length > 0 && dropArea.fileList[0].path === sourcePath)
                crossfadePreview(previewUrl)
        }
        // Single aggregate signal drives the live preview (Q2) — one handler
        // replaces the previous 28 per-parameter handlers.
        function onRenderParamsChanged() {
            previewDebounce.restart();
            // Keep the width/height fields in sync when the backend recalculates
            // them (aspect-ratio presets, screen detect). Guard against clobbering
            // an in-progress edit (Q16).
            if (!widthInput.activeFocus)
                widthInput.text = processor.targetWidth;
            if (!heightInput.activeFocus)
                heightInput.text = processor.targetHeight;
        }
    }
}
