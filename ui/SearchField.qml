import QtQuick

Rectangle {
    id: root

    property alias text: input.text

    signal edited
    signal accepted
    signal downPressed
    signal upPressed

    implicitHeight: 40
    radius: height / 2
    color: Theme.surface
    border.width: input.activeFocus ? 1 : 0
    border.color: Theme.accent

    function focusInput(): void {
        input.forceActiveFocus();
        input.selectAll();
    }

    Label {
        id: searchIcon

        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        text: Theme.iconSearch
        color: Theme.subtext
        font.pixelSize: 18
    }
    TextInput {
        id: input

        anchors.left: searchIcon.right
        anchors.right: parent.right
        anchors.leftMargin: 10
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        clip: true
        focus: true
        color: Theme.text
        selectionColor: Theme.accent
        selectedTextColor: Theme.mantle
        font.family: Theme.font
        font.pixelSize: 14
        onTextEdited: root.edited()
        onAccepted: root.accepted()
        Keys.onDownPressed: root.downPressed()
        Keys.onUpPressed: root.upPressed()
        Keys.onEscapePressed: focus = false
    }
    Label {
        anchors.left: input.left
        anchors.verticalCenter: parent.verticalCenter
        visible: input.text === ""
        text: "Search YouTube Music"
        color: Theme.subtext
    }
}
