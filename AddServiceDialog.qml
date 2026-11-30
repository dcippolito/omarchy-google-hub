import QtQuick
import QtQuick.Layouts

Item {
  id: dialogRoot

  required property var hubTheme
  required property var categories
  property string planLabel: "Plan Perk"

  signal closeRequested()
  signal submitted(string name, string target, string category, string description, string kind, bool planPerk, string planNote)

  property string selectedCategory: "workspace"
  property string selectedKind: "web"
  property bool hasPlanPerk: false

  onVisibleChanged: {
    if (visible) {
      nameInput.text = ""
      targetInput.text = ""
      descInput.text = ""
      perkNoteInput.text = ""
      selectedCategory = "workspace"
      selectedKind = "web"
      hasPlanPerk = false
      Qt.callLater(function() { nameInput.forceActiveFocus() })
    }
  }

  function submitForm() {
    dialogRoot.submitted(
      nameInput.text,
      targetInput.text,
      dialogRoot.selectedCategory,
      descInput.text,
      dialogRoot.selectedKind,
      dialogRoot.hasPlanPerk,
      perkNoteInput.text
    )
  }

  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(0, 0, 0, 0.62)

    MouseArea {
      anchors.fill: parent
      onClicked: dialogRoot.closeRequested()
    }
  }

  Rectangle {
    anchors.centerIn: parent
    width: Math.min(480, parent.width - 48)
    height: formCol.implicitHeight + 36
    radius: hubTheme.radius
    color: hubTheme.surfaceElevated
    border.width: 1
    border.color: hubTheme.border

    MouseArea { anchors.fill: parent }

    ColumnLayout {
      id: formCol
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: 18
      spacing: 12

      RowLayout {
        Layout.fillWidth: true

        Text {
          textFormat: Text.PlainText
          Layout.fillWidth: true
          text: "Add Custom Service"
          color: hubTheme.foreground
          font.family: hubTheme.fontFamily
          font.pixelSize: 16
          font.weight: Font.DemiBold
        }

        Rectangle {
          Layout.preferredWidth: 26
          Layout.preferredHeight: 26
          radius: Math.min(4, hubTheme.radius)
          color: dlgCloseMouse.containsMouse ? hubTheme.surface : "transparent"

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
            id: dlgCloseMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: dialogRoot.closeRequested()
          }
        }
      }

      // Name
      ColumnLayout {
        Layout.fillWidth: true
        spacing: 4

        Text {
          textFormat: Text.PlainText
          text: "Name"
          color: hubTheme.muted
          font.family: hubTheme.fontFamily
          font.pixelSize: 11
          font.weight: Font.Medium
        }

        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: 36
          radius: hubTheme.radius
          color: hubTheme.background
          border.width: nameInput.activeFocus ? 1.5 : 1
          border.color: nameInput.activeFocus ? hubTheme.accent : hubTheme.border

          TextInput {
            id: nameInput
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter
            color: hubTheme.foreground
            selectionColor: hubTheme.accent
            selectedTextColor: hubTheme.accentForeground
            font.family: hubTheme.fontFamily
            font.pixelSize: 13
            clip: true
            Keys.onReturnPressed: dialogRoot.submitForm()
            Keys.onEscapePressed: dialogRoot.closeRequested()
          }
        }
      }

      // Launch kind selector
      ColumnLayout {
        Layout.fillWidth: true
        spacing: 4

        Text {
          textFormat: Text.PlainText
          text: "Type"
          color: hubTheme.muted
          font.family: hubTheme.fontFamily
          font.pixelSize: 11
          font.weight: Font.Medium
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: 6

          Repeater {
            model: [
              { id: "web", label: "Web URL" },
              { id: "local", label: "Local App" },
              { id: "terminal", label: "Terminal CLI" }
            ]

            delegate: Rectangle {
              required property var modelData
              readonly property bool active: dialogRoot.selectedKind === modelData.id

              Layout.fillWidth: true
              Layout.preferredHeight: 32
              radius: hubTheme.radius
              color: active ? hubTheme.accent : hubTheme.background
              border.width: 1
              border.color: active ? hubTheme.accent : hubTheme.border

              Text {
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: modelData.label
                color: active ? hubTheme.accentForeground : hubTheme.muted
                font.family: hubTheme.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: dialogRoot.selectedKind = modelData.id
              }
            }
          }
        }
      }

      // URL / Command
      ColumnLayout {
        Layout.fillWidth: true
        spacing: 4

        Text {
          textFormat: Text.PlainText
          text: dialogRoot.selectedKind === "web" ? "URL" : "Command"
          color: hubTheme.muted
          font.family: hubTheme.fontFamily
          font.pixelSize: 11
          font.weight: Font.Medium
        }

        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: 36
          radius: hubTheme.radius
          color: hubTheme.background
          border.width: targetInput.activeFocus ? 1.5 : 1
          border.color: targetInput.activeFocus ? hubTheme.accent : hubTheme.border

          TextInput {
            id: targetInput
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter
            color: hubTheme.foreground
            selectionColor: hubTheme.accent
            selectedTextColor: hubTheme.accentForeground
            font.family: hubTheme.fontFamily
            font.pixelSize: 13
            clip: true
            Keys.onReturnPressed: dialogRoot.submitForm()
            Keys.onEscapePressed: dialogRoot.closeRequested()
          }
        }
      }

      // Category chips
      ColumnLayout {
        Layout.fillWidth: true
        spacing: 4

        Text {
          textFormat: Text.PlainText
          text: "Category"
          color: hubTheme.muted
          font.family: hubTheme.fontFamily
          font.pixelSize: 11
          font.weight: Font.Medium
        }

        Flow {
          Layout.fillWidth: true
          spacing: 6

          Repeater {
            model: dialogRoot.categories

            delegate: Rectangle {
              required property var modelData
              readonly property bool active: dialogRoot.selectedCategory === modelData.id

              height: 28
              width: catChipTxt.implicitWidth + 16
              radius: Math.min(4, hubTheme.radius)
              color: active ? hubTheme.accent : hubTheme.background
              border.width: 1
              border.color: active ? hubTheme.accent : hubTheme.border

              Text {
                id: catChipTxt
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: modelData.label
                color: active ? hubTheme.accentForeground : hubTheme.muted
                font.family: hubTheme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: dialogRoot.selectedCategory = modelData.id
              }
            }
          }
        }
      }

      // Description
      ColumnLayout {
        Layout.fillWidth: true
        spacing: 4

        Text {
          textFormat: Text.PlainText
          text: "Description"
          color: hubTheme.muted
          font.family: hubTheme.fontFamily
          font.pixelSize: 11
          font.weight: Font.Medium
        }

        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: 36
          radius: hubTheme.radius
          color: hubTheme.background
          border.width: descInput.activeFocus ? 1.5 : 1
          border.color: descInput.activeFocus ? hubTheme.accent : hubTheme.border

          TextInput {
            id: descInput
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter
            color: hubTheme.foreground
            selectionColor: hubTheme.accent
            selectedTextColor: hubTheme.accentForeground
            font.family: hubTheme.fontFamily
            font.pixelSize: 13
            clip: true
            Keys.onReturnPressed: dialogRoot.submitForm()
            Keys.onEscapePressed: dialogRoot.closeRequested()
          }
        }
      }

      // Plan perk toggle + note
      RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Rectangle {
          Layout.preferredHeight: 32
          Layout.preferredWidth: perkToggleTxt.implicitWidth + 20
          radius: hubTheme.radius
          color: dialogRoot.hasPlanPerk ? hubTheme.accent : hubTheme.background
          border.width: 1
          border.color: dialogRoot.hasPlanPerk ? hubTheme.accent : hubTheme.border

          Text {
            id: perkToggleTxt
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: "✦ " + dialogRoot.planLabel
            color: dialogRoot.hasPlanPerk ? hubTheme.accentForeground : hubTheme.muted
            font.family: hubTheme.fontFamily
            font.pixelSize: 12
            font.weight: Font.Medium
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: dialogRoot.hasPlanPerk = !dialogRoot.hasPlanPerk
          }
        }

        Rectangle {
          visible: dialogRoot.hasPlanPerk
          Layout.fillWidth: true
          Layout.preferredHeight: 32
          radius: hubTheme.radius
          color: hubTheme.background
          border.width: perkNoteInput.activeFocus ? 1.5 : 1
          border.color: perkNoteInput.activeFocus ? hubTheme.accent : hubTheme.border

          TextInput {
            id: perkNoteInput
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter
            color: hubTheme.foreground
            font.family: hubTheme.fontFamily
            font.pixelSize: 12
            clip: true
            Keys.onReturnPressed: dialogRoot.submitForm()
            Keys.onEscapePressed: dialogRoot.closeRequested()
          }

          Text {
            textFormat: Text.PlainText
            anchors.fill: parent
            anchors.leftMargin: 10
            verticalAlignment: Text.AlignVCenter
            visible: perkNoteInput.text.length === 0
            text: "Perk note (optional)"
            color: hubTheme.muted
            font.family: hubTheme.fontFamily
            font.pixelSize: 12
          }
        }
      }

      // Action buttons
      RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 8

        Item { Layout.fillWidth: true }

        Rectangle {
          Layout.preferredHeight: 34
          Layout.preferredWidth: cancelTxt.implicitWidth + 24
          radius: hubTheme.radius
          color: hubTheme.background
          border.width: 1
          border.color: hubTheme.border

          Text {
            textFormat: Text.PlainText
            id: cancelTxt
            anchors.centerIn: parent
            text: "Cancel"
            color: hubTheme.muted
            font.family: hubTheme.fontFamily
            font.pixelSize: 12
            font.weight: Font.Medium
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: dialogRoot.closeRequested()
          }
        }

        Rectangle {
          Layout.preferredHeight: 34
          Layout.preferredWidth: saveTxt.implicitWidth + 24
          radius: hubTheme.radius
          color: hubTheme.accent

          Text {
            textFormat: Text.PlainText
            id: saveTxt
            anchors.centerIn: parent
            text: "Save"
            color: hubTheme.accentForeground
            font.family: hubTheme.fontFamily
            font.pixelSize: 12
            font.weight: Font.DemiBold
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: dialogRoot.submitForm()
          }
        }
      }
    }
  }
}
