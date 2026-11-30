import QtQuick
import QtQuick.Layouts

Item {
  id: overlay
  required property var hubTheme
  signal closeRequested()

  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(0, 0, 0, 0.62)

    MouseArea {
      anchors.fill: parent
      onClicked: overlay.closeRequested()
    }
  }

  Rectangle {
    anchors.centerIn: parent
    width: Math.min(720, parent.width - 48)
    height: contentCol.implicitHeight + 36
    radius: hubTheme.radius
    color: hubTheme.surfaceElevated
    border.width: 1
    border.color: hubTheme.border

    MouseArea { anchors.fill: parent }

    ColumnLayout {
      id: contentCol
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: 18
      spacing: 14

      RowLayout {
        Layout.fillWidth: true

        Text {
          textFormat: Text.PlainText
          Layout.fillWidth: true
          text: "Keyboard Shortcuts"
          color: hubTheme.foreground
          font.family: hubTheme.fontFamily
          font.pixelSize: 16
          font.weight: Font.DemiBold
        }

        Rectangle {
          Layout.preferredWidth: 26
          Layout.preferredHeight: 26
          radius: Math.min(4, hubTheme.radius)
          color: closeMouse.containsMouse ? hubTheme.surface : "transparent"

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: "×"
            color: hubTheme.muted
            font.family: hubTheme.fontFamily
            font.pixelSize: 16
            font.weight: Font.Bold
          }

          MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: overlay.closeRequested()
          }
        }
      }

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: hubTheme.border
      }

      GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 18
        rowSpacing: 8

        Repeater {
          model: [
            { keys: "Space / Enter", desc: "Launch selected service & close" },
            { keys: "Shift + Enter", desc: "Open in Tab (or Web App) & close" },
            { keys: "/  or  Ctrl+F", desc: "Focus search" },
            { keys: "Arrows / H J K L", desc: "Move selection in grid" },
            { keys: "1–9 / Tab", desc: "Switch views and categories" },
            { keys: "P", desc: "Pin or unpin selected service" },
            { keys: "U", desc: "Toggle plan filter (when on paid plan)" },
            { keys: "M", desc: "Toggle Web App / Tab default" },
            { keys: "N / Ctrl+N", desc: "Add custom service" },
            { keys: "C", desc: "Copy URL or command" },
            { keys: "Delete", desc: "Hide or remove selected service" },
            { keys: "Ctrl+Z / Ctrl+Shift+Z", desc: "Undo / redo changes" },
            { keys: "?", desc: "Toggle this shortcut overlay" },
            { keys: "Esc / Q", desc: "Close Google Hub popup" }
          ]

          delegate: RowLayout {
            required property var modelData
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
              Layout.preferredHeight: 24
              Layout.preferredWidth: Math.max(136, keyTxt.implicitWidth + 14)
              radius: Math.min(4, hubTheme.radius)
              color: hubTheme.background
              border.width: 1
              border.color: hubTheme.border

              Text {
                id: keyTxt
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: modelData.keys
                color: hubTheme.accent
                font.family: hubTheme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
              }
            }

            Text {
              textFormat: Text.PlainText
              Layout.fillWidth: true
              text: modelData.desc
              color: hubTheme.foreground
              font.family: hubTheme.fontFamily
              font.pixelSize: 12
              elide: Text.ElideRight
            }
          }
        }
      }
    }
  }
}
