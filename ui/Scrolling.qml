pragma Singleton

import QtQuick
import Quickshell

// Whether something is scrolling. The rows that pass under the mouse don't
// react to it meanwhile: showing their buttons and shortening their titles
// for each of them makes the scrolling stutter.
Singleton {
    id: root

    property int activeCount: 0
    readonly property bool isActive: activeCount > 0
}
