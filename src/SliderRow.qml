// SPDX-FileCopyrightText: 2026 [NAME] <[EMAIL]>
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami

// One render-parameter row: label + reset button + slider + persistent value.
// Replaces the 13 hand-copied ToolButton+Slider pairs in Main.qml.
// SliderRow never touches preview timers: every processor setter emits
// the aggregate renderParamsChanged, which drives the debounced preview.
RowLayout {
    id: root

    Layout.fillWidth: true

    property string iconSource
    property string resetLabel                 // tooltip + accessible name of the reset button
    property string labelText: root.resetLabel.startsWith("Reset ")
                                ? root.resetLabel.substring(6)
                                : root.resetLabel   // visible row label
    property real resetValue: 0                // default the reset button restores
    property var resetAction: null             // optional JS callback replacing the default reset
    property string displayText: ""            // persistent value text (right side)
    signal userMoved()

    property alias value: slider.value
    property alias from: slider.from
    property alias to: slider.to
    property alias stepSize: slider.stepSize

    spacing: Kirigami.Units.smallSpacing

    Controls.Label {
        text: root.labelText
        Layout.preferredWidth: Kirigami.Units.gridUnit * 6
        elide: Text.ElideRight
        color: Kirigami.Theme.textColor
    }

    Controls.ToolButton {
        display: Controls.AbstractButton.IconOnly
        contentItem: ThemedIcon { source: root.iconSource }
        Controls.ToolTip.text: root.resetLabel
        Controls.ToolTip.visible: hovered
        Controls.ToolTip.delay: 400
        Accessible.name: root.resetLabel
        onClicked: {
            if (root.resetAction !== null) {
                root.resetAction()
            } else {
                slider.value = root.resetValue
            }
            root.userMoved()
        }
    }

    Controls.Slider {
        id: slider
        Layout.fillWidth: true
        Accessible.name: root.labelText
        onMoved: root.userMoved()
    }

    Controls.Label {
        text: root.displayText
        Layout.preferredWidth: Kirigami.Units.gridUnit * 4
        horizontalAlignment: Text.AlignRight
        color: Kirigami.Theme.textColor
        opacity: 0.85
    }
}
