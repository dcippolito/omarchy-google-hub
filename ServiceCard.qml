import QtQuick
import QtQuick.Layouts
import "GhubModel.js" as GhubModel

Rectangle {
  id: card

  required property var service
  required property var hubTheme
  property bool selected: false
  property bool openAsWebApp: true

  signal activated(bool forceTab)
  signal selectedRequested()
  signal pinToggled()
  signal contextRequested(real cardX, real cardY)

  readonly property bool showTierBadge: service.kind === "web" && service.tierIncluded && service.tierBadge.length > 0
  readonly property bool showLocalBadge: service.kind !== "web"
  readonly property color badgeInk: Qt.color(GhubModel.readableBadgeColor(service.color, hubTheme ? hubTheme.isDark : true))

  radius: hubTheme.radius
  color: selected ? hubTheme.surfaceElevated
       : cardMouse.containsMouse ? hubTheme.surfaceElevated
       : hubTheme.surface
  border.width: selected ? 1.5 : 1
  border.color: selected ? hubTheme.accent
              : cardMouse.containsMouse ? Qt.lighter(hubTheme.border, 1.35)
              : hubTheme.border

  MouseArea {
    id: cardMouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onClicked: function(mouse) {
      if (mouse.button === Qt.RightButton) {
        card.contextRequested(mouse.x, mouse.y)
        return
      }
      var altMode = (mouse.button === Qt.MiddleButton) || ((mouse.modifiers & Qt.ShiftModifier) !== 0)
      card.activated(altMode)
    }
  }

  ColumnLayout {
    anchors.fill: parent
    anchors.margins: 12
    spacing: 7

    // Top row: tinted badge, title/domain, plan/local pill, pin toggle
    RowLayout {
      Layout.fillWidth: true
      spacing: 8

      Rectangle {
        Layout.preferredWidth: 34
        Layout.preferredHeight: 34
        radius: hubTheme.radius
        color: Qt.rgba(card.badgeInk.r, card.badgeInk.g, card.badgeInk.b, 0.20)
        border.width: 1
        border.color: Qt.rgba(card.badgeInk.r, card.badgeInk.g, card.badgeInk.b, 0.55)

        Text {
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: service.badge
          color: card.badgeInk
          font.family: hubTheme.fontFamily
          font.pixelSize: 12
          font.weight: Font.Bold
        }
      }

      ColumnLayout {
        Layout.fillWidth: true
        spacing: 1

        Text {
          textFormat: Text.PlainText
          Layout.fillWidth: true
          text: service.name
          horizontalAlignment: Text.AlignLeft
          color: hubTheme.foreground
          font.family: hubTheme.fontFamily
          font.pixelSize: 13
          font.weight: Font.DemiBold
          elide: Text.ElideRight
        }

        Text {
          textFormat: Text.PlainText
          Layout.fillWidth: true
          text: service.displayTarget
          horizontalAlignment: Text.AlignLeft
          color: hubTheme.muted
          font.family: hubTheme.fontFamily
          font.pixelSize: 11
          elide: Text.ElideRight
        }
      }

      // Plan badge (ONE / PRO / ULTRA) or LOCAL badge pill
      Rectangle {
        visible: card.showTierBadge || card.showLocalBadge
        Layout.preferredHeight: 19
        Layout.preferredWidth: badgePillText.implicitWidth + 8
        radius: Math.min(4, hubTheme.radius)
        color: (card.showTierBadge || (card.showLocalBadge && service.tierIncluded))
               ? Qt.rgba(hubTheme.accent.r, hubTheme.accent.g, hubTheme.accent.b, 0.16)
               : "transparent"
        border.width: 1
        border.color: (card.showTierBadge || (card.showLocalBadge && service.tierIncluded))
                      ? Qt.rgba(hubTheme.accent.r, hubTheme.accent.g, hubTheme.accent.b, 0.55)
                      : hubTheme.border

        Text {
          id: badgePillText
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: card.showLocalBadge ? "LOCAL" : service.tierBadge
          color: (card.showTierBadge || (card.showLocalBadge && service.tierIncluded)) ? hubTheme.accent : hubTheme.muted
          font.family: hubTheme.fontFamily
          font.pixelSize: 9
          font.weight: Font.Bold
          font.letterSpacing: 0.5
        }
      }

      // Pin button (catches its own click so it does not launch the card)
      Rectangle {
        Layout.preferredWidth: 22
        Layout.preferredHeight: 22
        radius: Math.min(4, hubTheme.radius)
        color: pinMouse.containsMouse ? hubTheme.background : "transparent"

        Text {
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: service.pinned ? "★" : "☆"
          color: service.pinned ? hubTheme.accent
               : (cardMouse.containsMouse || pinMouse.containsMouse || card.selected) ? hubTheme.muted
               : Qt.rgba(hubTheme.foreground.r, hubTheme.foreground.g, hubTheme.foreground.b, 0.18)
          font.family: hubTheme.fontFamily
          font.pixelSize: 13
        }

        MouseArea {
          id: pinMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: card.pinToggled()
        }
      }
    }

    // Description
    Text {
      textFormat: Text.PlainText
      Layout.fillWidth: true
      Layout.fillHeight: true
      text: service.description
      horizontalAlignment: Text.AlignLeft
      verticalAlignment: Text.AlignTop
      color: hubTheme.muted
      font.family: hubTheme.fontFamily
      font.pixelSize: 12
      lineHeight: 1.25
      wrapMode: Text.WordWrap
      maximumLineCount: 2
      elide: Text.ElideRight
    }

    // Footer: plan perk note (when plan is active) or category + quick Tab / App button
    RowLayout {
      Layout.fillWidth: true
      spacing: 6

      Text {
        textFormat: Text.PlainText
        Layout.fillWidth: true
        text: service.tierNote.length > 0 ? ("✦ " + service.tierNote) : service.categoryLabel
        color: service.tierNote.length > 0 ? hubTheme.accent : hubTheme.muted
        font.family: hubTheme.fontFamily
        font.pixelSize: 11
        font.weight: service.tierNote.length > 0 ? Font.Medium : Font.Normal
        elide: Text.ElideRight
      }

      Rectangle {
        visible: service.kind === "web" && (cardMouse.containsMouse || card.selected)
        Layout.preferredHeight: 20
        Layout.preferredWidth: altLaunchText.implicitWidth + 10
        radius: Math.min(4, hubTheme.radius)
        color: altMouse.containsMouse ? hubTheme.accent : hubTheme.background
        border.width: 1
        border.color: altMouse.containsMouse ? hubTheme.accent : hubTheme.border

        Text {
          id: altLaunchText
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: card.openAsWebApp ? "Tab ↗" : "App ↗"
          color: altMouse.containsMouse ? hubTheme.accentForeground : hubTheme.muted
          font.family: hubTheme.fontFamily
          font.pixelSize: 10
          font.weight: Font.Medium
        }

        MouseArea {
          id: altMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: card.activated(true)
        }
      }
    }
  }
}
