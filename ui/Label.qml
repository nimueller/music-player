import QtQuick

// Titles come from the network: never interpret them as rich text.
Text {
    textFormat: Text.PlainText
    elide: Text.ElideRight
    color: Theme.text
    font.family: Theme.font
    font.pixelSize: 14
}
