pragma Singleton

import QtQuick
import Quickshell

// Catppuccin Macchiato
Singleton {
    readonly property color text: "#cad3f5"
    readonly property color subtext: "#a5adcb"
    readonly property color surface: "#363a4f"
    readonly property color surfaceHover: "#494d64"
    readonly property color base: "#24273a"
    readonly property color mantle: "#1e2030"
    readonly property color accent: "#b7bdf8"
    readonly property color like: "#ed8796"
    readonly property color error: "#ed8796"

    readonly property string font: "NotoSans Nerd Font"
    readonly property int spacing: 12
    readonly property int radius: 12
    readonly property int scrollBarWidth: 12 // the content leaves it free
    readonly property int animation: 120

    // Nerd Font glyphs (Material Design Icons)
    readonly property string iconPlay: String.fromCodePoint(0xf040a)
    readonly property string iconPause: String.fromCodePoint(0xf03e4)
    readonly property string iconNext: String.fromCodePoint(0xf04ad)
    readonly property string iconPrevious: String.fromCodePoint(0xf04ae)
    readonly property string iconShuffle: String.fromCodePoint(0xf049d)
    readonly property string iconRepeat: String.fromCodePoint(0xf0456)
    readonly property string iconRepeatOne: String.fromCodePoint(0xf0458)
    readonly property string iconLike: String.fromCodePoint(0xf02d1)
    readonly property string iconLikeOutline: String.fromCodePoint(0xf02d5)
    readonly property string iconVolume: String.fromCodePoint(0xf057e)
    readonly property string iconAdd: String.fromCodePoint(0xf0415)
    readonly property string iconPlayNext: String.fromCodePoint(0xf0411)
    readonly property string iconRemove: String.fromCodePoint(0xf0156)
    readonly property string iconUp: String.fromCodePoint(0xf0143)
    readonly property string iconDown: String.fromCodePoint(0xf0140)
    readonly property string iconSearch: String.fromCodePoint(0xf0349)
    readonly property string iconAddToPlaylist: String.fromCodePoint(0xf0412)
    readonly property string iconRadio: String.fromCodePoint(0xf0439)
    readonly property string iconRefresh: String.fromCodePoint(0xf0450)
    readonly property string iconBack: String.fromCodePoint(0xf004d)
    readonly property string iconWindow: String.fromCodePoint(0xf03cc)
    readonly property string iconPin: String.fromCodePoint(0xf0403)
    readonly property string iconUnpin: String.fromCodePoint(0xf0404)
    readonly property string iconSort: String.fromCodePoint(0xf04ba)
    readonly property string iconCheck: String.fromCodePoint(0xf012c)
    readonly property string iconMusic: String.fromCodePoint(0xf075a)
}
