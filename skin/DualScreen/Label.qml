import QtQuick

Text {
    color: "#f2f2f2"
    elide: Text.ElideRight
    font.family: "Open Sans"
    // Names of songs can have < and > in them.
    textFormat: Text.PlainText
    verticalAlignment: Text.AlignVCenter
}
