// SPDX-FileCopyrightText: 2026 [NAME] <[EMAIL]>
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami

// One selectable tile in the pattern grid. Unifies the three former
// per-category delegates (SVG-geo, tiled, motif) that differed only in
// how Main.qml computes typeIdx and the thumbnail source.
Rectangle {
    id: tile

    property int typeIdx              // absolute pattern id fed to the processor
    property url thumbSource
    property int thumbSize: 48        // source render size for the thumbnail
    property string tileName: ""      // tooltip / accessible name
    property bool selected            // this tile is the active pattern
    property bool mixMode             // multi-select mix mode active
    property bool mixSelected         // in mix mode: this tile is in the mix
    signal tileClicked()

    implicitWidth: 52
    implicitHeight: 52
    radius: Kirigami.Units.cornerRadius
    border.width: mixMode ? (mixSelected ? 3 : 0) : (selected ? 3 : 1)
    border.color: mixMode
                  ? (mixSelected ? Kirigami.Theme.highlightColor
                                 : Kirigami.Theme.textColor)
                  : (selected ? Kirigami.Theme.highlightColor
                              : Kirigami.Theme.textColor)
    opacity: mixMode ? (mixSelected ? 1.0 : 0.4) : 1.0

    Image {
        anchors.fill: parent
        anchors.margins: 2
        source: tile.thumbSource
        fillMode: Image.PreserveAspectFit
        cache: false
        sourceSize.width: tile.thumbSize
        sourceSize.height: tile.thumbSize
    }

    Controls.Button {
        anchors.fill: parent
        opacity: 0
        Accessible.name: tile.tileName
        Controls.ToolTip.text: tile.tileName
        Controls.ToolTip.visible: hovered && tile.tileName.length > 0
        Controls.ToolTip.delay: 400
        onClicked: tile.tileClicked()
    }
}
