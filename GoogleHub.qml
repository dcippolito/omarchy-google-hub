import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "GhubModel.js" as GhubModel

Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var shell: null
  property var manifest: null

  readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
  readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")
  // Resolve catalog.json relative to this QML file so the plugin works from any install folder.
  readonly property string catalogPath: decodeURIComponent(String(Qt.resolvedUrl("catalog.json")).replace(/^file:\/\//, ""))
  readonly property string statePath: configHome + "/ghub/state.json"
  readonly property string themeColorsPath: stateHome + "/omarchy/current/theme/colors.toml"
  property var themeToml: ({})

  property bool opened: false
  property string activeView: "all"
  property string searchQuery: ""
  onSearchQueryChanged: if (searchInput.text !== searchQuery) searchInput.text = searchQuery
  property bool tierOnly: false
  property int selectedIndex: 0

  property bool helpVisible: false
  property bool addDialogVisible: false
  property bool planMenuVisible: false
  property bool contextMenuVisible: false
  property var contextService: null
  property real contextX: 0
  property real contextY: 0

  property string statusMessage: ""
  property bool statusIsError: false

  property var catalog: ({ categories: [], categoryMap: ({}), services: [], localBinaries: [] })
  property var userState: ({ version: 1, plan: "standard", openAsWebApp: true, pinned: [], recent: [], hidden: [], custom: [] })
  property string rawStateText: ""
  property bool stateFileReady: false
  property var installedBins: null

  property var undoStack: []
  property var redoStack: []

  property var viewList: []
  property var serviceList: []
  property var countStats: ({ total: 0, tier: 0, pinned: 0, hidden: 0 })

  readonly property string activePlan: GhubModel.normalizePlan(userState ? userState.plan : "standard")
  readonly property var activePlanInfo: GhubModel.planInfo(activePlan)
  readonly property bool hasPaidPlan: activePlan !== "standard"
  readonly property bool modalOpen: helpVisible || addDialogVisible || contextMenuVisible || planMenuVisible
  readonly property bool canUndo: undoStack.length > 0
  readonly property bool canRedo: redoStack.length > 0
  readonly property int visibleCount: serviceList.length

  // Theme tokens derived live from Omarchy's active colors.toml + shell palette,
  // matching the original Google Hub app's high-contrast surfaces and crisp UI font.
  readonly property QtObject themeObj: QtObject {
    id: themeObj

    function blend(a, b, weightB) {
      var ca = Qt.color(a)
      var cb = Qt.color(b)
      var wa = 1.0 - weightB
      return Qt.rgba(ca.r * wa + cb.r * weightB, ca.g * wa + cb.g * weightB, ca.b * wa + cb.b * weightB, 1.0)
    }

    function colorLum(c) {
      var col = Qt.color(c)
      function lin(v) { return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
      return 0.2126 * lin(col.r) + 0.7152 * lin(col.g) + 0.0722 * lin(col.b)
    }

    function contrastFg(c) {
      return colorLum(c) > 0.179 ? Qt.color("#101010") : Qt.color("#ffffff")
    }

    readonly property var raw: root.themeToml
    readonly property color background: raw.background ? Qt.color(raw.background) : Commons.Color.background
    readonly property color baseForeground: raw.foreground ? Qt.color(raw.foreground) : Commons.Color.foreground
    readonly property color foreground: raw.bright_foreground ? Qt.color(raw.bright_foreground) : baseForeground
    readonly property color accent: raw.accent ? Qt.color(raw.accent) : Commons.Color.accent
    readonly property color accentForeground: contrastFg(accent)
    readonly property bool isDark: colorLum(background) < 0.35

    readonly property color surface: raw.lighter_background
      ? blend(background, raw.lighter_background, 0.72)
      : blend(background, baseForeground, 0.05)
    readonly property color surfaceElevated: raw.lighter_background
      ? Qt.color(raw.lighter_background)
      : blend(background, baseForeground, 0.10)
    readonly property color border: blend(surfaceElevated, baseForeground, 0.16)
    readonly property color muted: raw.light_foreground
      ? Qt.color(raw.light_foreground)
      : blend(background, baseForeground, 0.68)
    readonly property color sidebarBg: raw.dark_background
      ? Qt.color(raw.dark_background)
      : Qt.darker(background, 1.2)
    readonly property color footerBg: raw.dark_background
      ? Qt.color(raw.dark_background)
      : Qt.darker(background, 1.18)
    readonly property color scrim: Commons.Color.menu.scrim
    readonly property color menuBorder: Commons.Color.menu.border
    readonly property var borderSpec: Border.surfaceSpec("menu", "border", menuBorder, Math.max(1, Style.space(2)))
    readonly property int radius: Style.cornerRadius
    readonly property string fontFamily: "sans-serif"
  }

  Connections {
    target: Commons.Color
    function onBackgroundChanged() { themeColorsFile.reload() }
    function onAccentChanged() { themeColorsFile.reload() }
    function onForegroundChanged() { themeColorsFile.reload() }
  }

  function formatInt(n) {
    return Commons.I18n.formatNumber(Number(n || 0), 0)
  }

  function detectLocalBinaries() {
    var bins = (root.catalog && Array.isArray(root.catalog.localBinaries)) ? root.catalog.localBinaries : []
    if (bins.length === 0) {
      root.installedBins = ({})
      return
    }
    if (binProbeProc.running) return
    binProbeProc.command = [
      "bash", "-lc",
      'for b in "$@"; do command -v "$b" >/dev/null 2>&1 && printf "%s\\n" "$b"; done',
      "bash"
    ].concat(bins)
    binProbeProc.running = true
  }

  function open(payloadJson) {
    var payload = ({})
    try { payload = JSON.parse(payloadJson || "{}") } catch (e) { payload = ({}) }

    if (root.catalog.services.length === 0) catalogFile.reload()
    themeColorsFile.reload()
    stateFile.reload()
    root.detectLocalBinaries()

    if (typeof payload.view === "string" && payload.view) root.activeView = payload.view
    root.helpVisible = false
    root.addDialogVisible = false
    root.planMenuVisible = false
    root.contextMenuVisible = false
    root.contextService = null
    root.statusMessage = ""
    root.statusIsError = false
    root.rebuildAll()
    root.opened = true
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function close() {
    root.helpVisible = false
    root.addDialogVisible = false
    root.planMenuVisible = false
    root.contextMenuVisible = false
    root.contextService = null
    root.opened = false
  }

  function dismiss() {
    root.close()
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide((root.manifest && root.manifest.id) || "omarchy-google-hub")
  }

  function toggle() {
    if (root.opened) root.dismiss()
    else root.open("{}")
  }

  function ping() { return "ok" }

  function themeInfo() {
    return JSON.stringify({
      background: String(themeObj.background),
      sidebarBg: String(themeObj.sidebarBg),
      surface: String(themeObj.surface),
      surfaceElevated: String(themeObj.surfaceElevated),
      border: String(themeObj.border),
      foreground: String(themeObj.foreground),
      muted: String(themeObj.muted),
      accent: String(themeObj.accent),
      accentForeground: String(themeObj.accentForeground),
      fontFamily: themeObj.fontFamily,
      isDark: themeObj.isDark
    })
  }

  function setStatus(msg, isError) {
    root.statusMessage = String(msg || "")
    root.statusIsError = !!isError
    statusAutoHide.stop()
    if (root.statusMessage.length > 0 && !root.statusIsError)
      statusAutoHide.start()
  }

  function clearStatus() {
    statusAutoHide.stop()
    root.statusMessage = ""
    root.statusIsError = false
  }

  function loadCatalog(raw) {
    root.catalog = GhubModel.parseCatalog(raw)
    root.userState = GhubModel.parseState(root.rawStateText, root.catalog)
    root.detectLocalBinaries()
    root.rebuildAll()
  }

  function loadState(raw) {
    root.rawStateText = raw || ""
    root.userState = GhubModel.parseState(root.rawStateText, root.catalog)
    if (!root.hasPaidPlan) {
      root.tierOnly = false
      if (root.activeView === "tier") root.activeView = "all"
    }
    root.rebuildAll()
  }

  function persistState(nextState) {
    root.userState = nextState
    if (GhubModel.normalizePlan(nextState.plan) === "standard") {
      root.tierOnly = false
      if (root.activeView === "tier") root.activeView = "all"
    }
    var serialized = GhubModel.serializeState(nextState)
    root.rawStateText = serialized
    if (root.stateFileReady) {
      stateFile.setText(serialized)
    } else {
      Util.execArgv(["bash", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"', "bash", root.statePath, serialized])
    }
    root.rebuildAll()
  }

  function pushUndoSnapshot() {
    var stack = root.undoStack.slice()
    stack.push(GhubModel.cloneState(root.userState))
    if (stack.length > 50) stack.shift()
    root.undoStack = stack
    root.redoStack = []
  }

  function undo() {
    if (root.undoStack.length === 0) return
    var uStack = root.undoStack.slice()
    var prev = uStack.pop()
    var rStack = root.redoStack.slice()
    rStack.push(GhubModel.cloneState(root.userState))
    root.undoStack = uStack
    root.redoStack = rStack
    root.persistState(prev)
    root.setStatus("Undid last change.", false)
  }

  function redo() {
    if (root.redoStack.length === 0) return
    var rStack = root.redoStack.slice()
    var next = rStack.pop()
    var uStack = root.undoStack.slice()
    uStack.push(GhubModel.cloneState(root.userState))
    root.redoStack = rStack
    root.undoStack = uStack
    root.persistState(next)
    root.setStatus("Redid change.", false)
  }

  function rebuildAll() {
    root.viewList = GhubModel.buildViews(root.catalog, root.userState, root.installedBins)
    root.countStats = GhubModel.counts(root.catalog, root.userState, root.installedBins)
    root.serviceList = GhubModel.queryServices(root.catalog, root.userState, root.activeView, root.searchQuery, root.tierOnly, root.installedBins)
    root.clampSelection()
  }

  function clampSelection() {
    if (root.serviceList.length <= 0) {
      root.selectedIndex = -1
    } else if (root.selectedIndex < 0) {
      root.selectedIndex = 0
    } else if (root.selectedIndex >= root.serviceList.length) {
      root.selectedIndex = root.serviceList.length - 1
    }
    if (root.selectedIndex >= 0 && root.opened) {
      Qt.callLater(function() {
        if (root.selectedIndex >= 0 && root.selectedIndex < root.serviceList.length)
          serviceGrid.positionViewAtIndex(root.selectedIndex, GridView.Contain)
      })
    }
  }

  function currentService() {
    if (root.selectedIndex >= 0 && root.selectedIndex < root.serviceList.length)
      return root.serviceList[root.selectedIndex]
    return null
  }

  function setPlan(planId) {
    var normalized = GhubModel.normalizePlan(planId)
    root.planMenuVisible = false
    if (normalized === root.activePlan) {
      keyCatcher.forceActiveFocus()
      return
    }
    root.pushUndoSnapshot()
    root.persistState(GhubModel.withSetPlan(root.userState, normalized))
    root.setStatus("Plan set to " + GhubModel.planInfo(normalized).label + ".", false)
    keyCatcher.forceActiveFocus()
  }

  function setView(viewId) {
    root.activeView = viewId
    root.selectedIndex = 0
    root.rebuildAll()
  }

  function jumpToView(idx) {
    if (idx >= 0 && idx < root.viewList.length) {
      root.setView(root.viewList[idx].id)
    }
  }

  function cycleView(delta) {
    if (root.viewList.length === 0) return
    var cur = 0
    for (var i = 0; i < root.viewList.length; i++) {
      if (root.viewList[i].id === root.activeView) { cur = i; break }
    }
    var next = (cur + delta + root.viewList.length) % root.viewList.length
    root.setView(root.viewList[next].id)
  }

  function setSearch(text) {
    root.searchQuery = text
    root.selectedIndex = 0
    root.rebuildAll()
  }

  function toggleTierFilter() {
    if (!root.hasPaidPlan) return
    root.tierOnly = !root.tierOnly
    root.selectedIndex = 0
    root.rebuildAll()
  }

  function setLaunchMode(asWebApp) {
    if ((root.userState.openAsWebApp !== false) === !!asWebApp) return
    root.pushUndoSnapshot()
    root.persistState(GhubModel.withSetLaunchMode(root.userState, asWebApp))
    root.setStatus(asWebApp ? "Default launch: Web App." : "Default launch: Browser Tab.", false)
  }

  function togglePin(service) {
    if (!service) return
    root.pushUndoSnapshot()
    var res = GhubModel.withToggledPin(root.userState, service.id)
    root.persistState(res.state)
    root.setStatus((res.nowPinned ? "Pinned " : "Unpinned ") + service.name + ".", false)
  }

  function copyTarget(service) {
    if (!service || !service.target) return
    Util.execArgv(["wl-copy", "--", service.target])
    root.setStatus("Copied " + (service.kind === "web" ? "URL" : "command") + " for " + service.name + ".", false)
  }

  function removeOrHide(service) {
    if (!service) return
    root.pushUndoSnapshot()
    var res = GhubModel.withRemovedOrHidden(root.catalog, root.userState, service.id)
    root.persistState(res.state)
    root.setStatus((res.removedCustom ? "Removed " : "Hid ") + service.name + ". Press Ctrl+Z to undo.", false)
  }

  function restoreHidden() {
    if (root.countStats.hidden <= 0) return
    root.pushUndoSnapshot()
    var res = GhubModel.withRestoredHidden(root.userState)
    root.persistState(res.state)
    root.setStatus("Restored " + root.formatInt(res.count) + " hidden services.", false)
  }

  function addCustomService(name, target, category, description, kind, planPerk, planNote) {
    var res = GhubModel.withAddedCustom(root.catalog, root.userState, name, target, category, description, kind, planPerk, planNote)
    if (!res.ok) {
      root.setStatus(res.error, true)
      return false
    }
    root.pushUndoSnapshot()
    root.persistState(res.state)
    root.addDialogVisible = false
    root.setStatus("Added " + res.name + ".", false)
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    return true
  }

  function launchService(service, invertMode) {
    if (!service) return
    if (!GhubModel.isSafeTarget(service.kind, service.target)) {
      root.setStatus("Refused unsafe target for " + service.name + ".", true)
      return
    }
    root.persistState(GhubModel.withRecordedRecent(root.userState, service.id))
    root.dismiss()

    if (service.kind === "local") {
      Util.execArgv(["uwsm-app", "--", service.target])
    } else if (service.kind === "terminal") {
      Util.execArgv(["omarchy-launch-terminal", service.target])
    } else {
      var asWebApp = root.userState.openAsWebApp !== false
      if (invertMode) asWebApp = !asWebApp
      if (asWebApp) Util.execArgv(["omarchy-launch-webapp", service.target])
      else Util.execArgv(["omarchy-launch-browser", service.target])
    }
  }

  function launchSelected(invertMode) {
    var svc = root.currentService()
    if (svc) root.launchService(svc, invertMode)
  }

  function openContextMenuFor(service, popupX, popupY) {
    root.planMenuVisible = false
    root.contextService = service
    var menuW = 210
    var menuH = service.kind === "web" ? 196 : 158
    root.contextX = Math.max(8, Math.min(popupContent.width - menuW - 8, popupX))
    root.contextY = Math.max(8, Math.min(popupContent.height - menuH - 8, popupY))
    root.contextMenuVisible = true
  }

  Timer {
    id: statusAutoHide
    interval: 4200
    repeat: false
    onTriggered: root.clearStatus()
  }

  Process {
    id: binProbeProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var found = ({})
        var lines = String(text || "").split("\n")
        for (var i = 0; i < lines.length; i++) {
          var b = lines[i].trim()
          if (b) found[b] = true
        }
        root.installedBins = found
        root.rebuildAll()
      }
    }
  }

  FileView {
    id: themeColorsFile
    path: root.themeColorsPath
    watchChanges: true
    printErrors: false
    onLoaded: root.themeToml = GhubModel.parseThemeToml(text())
    onLoadFailed: root.themeToml = ({})
    onFileChanged: reload()
  }

  FileView {
    id: catalogFile
    path: root.catalogPath
    watchChanges: true
    printErrors: false
    onLoaded: root.loadCatalog(text())
    onFileChanged: reload()
  }

  FileView {
    id: stateFile
    path: root.statePath
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onLoaded: {
      root.stateFileReady = true
      root.loadState(text())
    }
    onLoadFailed: {
      root.stateFileReady = false
      root.loadState("")
    }
    onFileChanged: reload()
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    WlrLayershell.namespace: "omarchy-menu"

    onShownChanged: {
      if (shown) Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    }

    // Dimmed desktop backdrop
    Rectangle {
      anchors.fill: parent
      color: themeObj.scrim
    }

    // Click outside popup to close
    MouseArea {
      anchors.fill: parent
      onClicked: root.dismiss()
    }

    // Centered floating Google Hub popup with Omarchy menu border chrome
    BorderSurface {
      id: popupFrame
      width: Math.min(Style.space(1180), panel.width - Style.gapsOut * 4)
      height: Math.min(Style.space(760), panel.height - Style.gapsOut * 4)
      anchors.centerIn: parent
      radius: themeObj.radius
      color: themeObj.background
      borderSpec: themeObj.borderSpec
      padding: 0
      clip: true

      MouseArea { anchors.fill: parent; onClicked: {} }

      Item {
        id: popupContent
        anchors.fill: parent
        anchors.topMargin: popupFrame.contentTopInset
        anchors.rightMargin: popupFrame.contentRightInset
        anchors.bottomMargin: popupFrame.contentBottomInset
        anchors.leftMargin: popupFrame.contentLeftInset
        clip: true

        Item {
          id: keyCatcher
          anchors.fill: parent
          focus: true

          Keys.onPressed: function(event) {
            var ctrl = !!(event.modifiers & Qt.ControlModifier)
            var shift = !!(event.modifiers & Qt.ShiftModifier)
            var alt = !!(event.modifiers & Qt.AltModifier)

            if (root.helpVisible) {
              if (event.key === Qt.Key_Escape || event.key === Qt.Key_Question || event.key === Qt.Key_Q) {
                root.helpVisible = false
              }
              event.accepted = true
              return
            }

            if (root.planMenuVisible) {
              if (event.key === Qt.Key_Escape) root.planMenuVisible = false
              event.accepted = true
              return
            }

            if (root.contextMenuVisible) {
              if (event.key === Qt.Key_Escape) root.contextMenuVisible = false
              event.accepted = true
              return
            }

            if (root.addDialogVisible) {
              if (event.key === Qt.Key_Escape) {
                root.addDialogVisible = false
                Qt.callLater(function() { keyCatcher.forceActiveFocus() })
                event.accepted = true
              }
              return
            }

            // Global shortcuts while grid has focus
            if (event.key === Qt.Key_Escape) {
              if (root.searchQuery.length > 0) root.setSearch("")
              else if (root.statusMessage.length > 0) root.clearStatus()
              else root.dismiss()
              event.accepted = true
            } else if (event.key === Qt.Key_Q && (ctrl || (!alt && !shift))) {
              root.dismiss()
              event.accepted = true
            } else if (event.key === Qt.Key_Slash || (ctrl && event.key === Qt.Key_F)) {
              searchInput.forceActiveFocus()
              searchInput.selectAll()
              event.accepted = true
            } else if (event.key === Qt.Key_Question) {
              root.contextMenuVisible = false
              root.planMenuVisible = false
              root.helpVisible = true
              event.accepted = true
            } else if ((ctrl && shift && event.key === Qt.Key_Z) || (ctrl && event.key === Qt.Key_Y)) {
              root.redo()
              event.accepted = true
            } else if (ctrl && event.key === Qt.Key_Z) {
              root.undo()
              event.accepted = true
            } else if (event.key === Qt.Key_N && (ctrl || (!alt && !shift))) {
              root.contextMenuVisible = false
              root.planMenuVisible = false
              root.addDialogVisible = true
              event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
              root.launchSelected(shift)
              event.accepted = true
            } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
              root.cycleView((shift || event.key === Qt.Key_Backtab) ? -1 : 1)
              event.accepted = true
            } else if (!ctrl && !alt && (event.key === Qt.Key_Right || event.key === Qt.Key_L)) {
              if (root.selectedIndex + 1 < root.visibleCount) {
                root.selectedIndex += 1
                serviceGrid.positionViewAtIndex(root.selectedIndex, GridView.Contain)
              }
              event.accepted = true
            } else if (!ctrl && !alt && (event.key === Qt.Key_Left || event.key === Qt.Key_H)) {
              if (root.selectedIndex > 0) {
                root.selectedIndex -= 1
                serviceGrid.positionViewAtIndex(root.selectedIndex, GridView.Contain)
              }
              event.accepted = true
            } else if (!ctrl && !alt && (event.key === Qt.Key_Down || event.key === Qt.Key_J)) {
              var colsDown = Math.max(1, serviceGrid.columnCount)
              var nextDown = Math.min(root.visibleCount - 1, root.selectedIndex + colsDown)
              if (nextDown >= 0) {
                root.selectedIndex = nextDown
                serviceGrid.positionViewAtIndex(root.selectedIndex, GridView.Contain)
              }
              event.accepted = true
            } else if (!ctrl && !alt && (event.key === Qt.Key_Up || event.key === Qt.Key_K)) {
              var colsUp = Math.max(1, serviceGrid.columnCount)
              var nextUp = Math.max(0, root.selectedIndex - colsUp)
              if (root.visibleCount > 0) {
                root.selectedIndex = nextUp
                serviceGrid.positionViewAtIndex(root.selectedIndex, GridView.Contain)
              }
              event.accepted = true
            } else if (!ctrl && !alt && event.key === Qt.Key_P) {
              root.togglePin(root.currentService())
              event.accepted = true
            } else if (!ctrl && !alt && event.key === Qt.Key_U) {
              root.toggleTierFilter()
              event.accepted = true
            } else if (!ctrl && !alt && event.key === Qt.Key_M) {
              root.setLaunchMode(!(root.userState.openAsWebApp !== false))
              event.accepted = true
            } else if (!ctrl && !alt && event.key === Qt.Key_C) {
              root.copyTarget(root.currentService())
              event.accepted = true
            } else if (!ctrl && !alt && event.key === Qt.Key_Delete) {
              root.removeOrHide(root.currentService())
              event.accepted = true
            } else if (!ctrl && !alt && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
              root.jumpToView(event.key - Qt.Key_1)
              event.accepted = true
            }
          }
        }

        RowLayout {
          anchors.fill: parent
          spacing: 0

          // --- Left Navigation Sidebar ---
          Rectangle {
            id: sidebar
            Layout.preferredWidth: 258
            Layout.fillHeight: true
            color: themeObj.sidebarBg

            Rectangle {
              anchors.top: parent.top
              anchors.bottom: parent.bottom
              anchors.right: parent.right
              width: 1
              color: themeObj.border
            }

            ColumnLayout {
              anchors.fill: parent
              anchors.margins: 14
              spacing: 10

              // Brand header + clickable subscription plan selector
              RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: 4
                spacing: 10

                // Crisp 4-tile Google emblem
                Rectangle {
                  width: 34
                  height: 34
                  radius: themeObj.radius
                  color: themeObj.surfaceElevated
                  border.width: 1
                  border.color: themeObj.border

                  Grid {
                    anchors.centerIn: parent
                    columns: 2
                    spacing: 3

                    Rectangle { width: 8; height: 8; radius: Math.min(2, themeObj.radius); color: "#4285F4" }
                    Rectangle { width: 8; height: 8; radius: Math.min(2, themeObj.radius); color: "#EA4335" }
                    Rectangle { width: 8; height: 8; radius: Math.min(2, themeObj.radius); color: "#34A853" }
                    Rectangle { width: 8; height: 8; radius: Math.min(2, themeObj.radius); color: "#FBBC05" }
                  }
                }

                ColumnLayout {
                  Layout.fillWidth: true
                  spacing: 2

                  Text {
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    text: "Google Hub"
                    color: themeObj.foreground
                    font.family: themeObj.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                  }

                  Rectangle {
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: Math.min(parent.width, planBtnLbl.implicitWidth + 10)
                    radius: Math.min(4, themeObj.radius)
                    color: (planBtnMouse.containsMouse || root.planMenuVisible) ? themeObj.surfaceElevated : "transparent"

                    Text {
                      id: planBtnLbl
                      textFormat: Text.PlainText
                      anchors.verticalCenter: parent.verticalCenter
                      anchors.left: parent.left
                      anchors.leftMargin: (planBtnMouse.containsMouse || root.planMenuVisible) ? 5 : 0
                      text: root.activePlanInfo.subtitle + " ▾"
                      color: root.hasPaidPlan ? themeObj.accent : themeObj.muted
                      font.family: themeObj.fontFamily
                      font.pixelSize: 11
                      font.weight: Font.Medium
                      elide: Text.ElideRight
                    }

                    MouseArea {
                      id: planBtnMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: {
                        root.contextMenuVisible = false
                        root.planMenuVisible = !root.planMenuVisible
                      }
                    }
                  }
                }
              }

              // Views and Categories list
              Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: navCol.implicitHeight
                clip: true

                ColumnLayout {
                  id: navCol
                  width: parent.width
                  spacing: 3

                  Repeater {
                    model: root.viewList

                    delegate: ColumnLayout {
                      required property var modelData
                      required property int index

                      Layout.fillWidth: true
                      spacing: 3

                      // Divider + label before the first category row
                      Item {
                        visible: modelData.section === "category"
                                 && index > 0
                                 && root.viewList[index - 1].section !== "category"
                        Layout.fillWidth: true
                        Layout.preferredHeight: 26

                        Rectangle {
                          anchors.top: parent.top
                          anchors.topMargin: 5
                          anchors.left: parent.left
                          anchors.right: parent.right
                          height: 1
                          color: themeObj.border
                        }

                        Text {
                          textFormat: Text.PlainText
                          anchors.left: parent.left
                          anchors.leftMargin: 8
                          anchors.bottom: parent.bottom
                          anchors.bottomMargin: 2
                          text: "CATEGORIES"
                          color: themeObj.muted
                          font.family: themeObj.fontFamily
                          font.pixelSize: 10
                          font.weight: Font.Bold
                          font.letterSpacing: 1.1
                        }
                      }

                      Rectangle {
                        id: navItem
                        readonly property bool isActive: root.activeView === modelData.id

                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        radius: themeObj.radius
                        color: isActive ? themeObj.surfaceElevated
                             : navMouse.containsMouse ? themeObj.surface
                             : "transparent"

                        Rectangle {
                          visible: navItem.isActive
                          anchors.left: parent.left
                          anchors.top: parent.top
                          anchors.bottom: parent.bottom
                          anchors.topMargin: 6
                          anchors.bottomMargin: 6
                          width: 3
                          radius: Math.min(2, themeObj.radius)
                          color: themeObj.accent
                        }

                        RowLayout {
                          anchors.fill: parent
                          anchors.leftMargin: 11
                          anchors.rightMargin: 10
                          spacing: 8

                          Text {
                            textFormat: Text.PlainText
                            Layout.fillWidth: true
                            text: modelData.label
                            horizontalAlignment: Text.AlignLeft
                            color: navItem.isActive ? themeObj.foreground : themeObj.muted
                            font.family: themeObj.fontFamily
                            font.pixelSize: 13
                            font.weight: navItem.isActive ? Font.DemiBold : Font.Normal
                            elide: Text.ElideRight
                          }

                          Text {
                            textFormat: Text.PlainText
                            text: root.formatInt(modelData.count)
                            color: navItem.isActive ? themeObj.accent : themeObj.muted
                            font.family: themeObj.fontFamily
                            font.pixelSize: 11
                            font.weight: navItem.isActive ? Font.DemiBold : Font.Normal
                          }
                        }

                        MouseArea {
                          id: navMouse
                          anchors.fill: parent
                          hoverEnabled: true
                          cursorShape: Qt.PointingHandCursor
                          onClicked: {
                            root.setView(modelData.id)
                            keyCatcher.forceActiveFocus()
                          }
                        }
                      }
                    }
                  }
                }
              }

              // Restore hidden button when items have been hidden
              Rectangle {
                visible: root.countStats.hidden > 0
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                radius: themeObj.radius
                color: restoreMouse.containsMouse ? themeObj.surfaceElevated : "transparent"
                border.width: 1
                border.color: themeObj.border

                Text {
                  textFormat: Text.PlainText
                  anchors.centerIn: parent
                  text: "Restore hidden (" + root.formatInt(root.countStats.hidden) + ")"
                  color: themeObj.muted
                  font.family: themeObj.fontFamily
                  font.pixelSize: 12
                }

                MouseArea {
                  id: restoreMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.restoreHidden()
                }
              }

              // Add custom service button
              Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                radius: themeObj.radius
                color: addBtnMouse.containsMouse ? themeObj.surfaceElevated : themeObj.surface
                border.width: 1
                border.color: addBtnMouse.containsMouse ? themeObj.accent : themeObj.border

                RowLayout {
                  anchors.centerIn: parent
                  spacing: 6

                  Text {
                    textFormat: Text.PlainText
                    text: "+"
                    color: themeObj.accent
                    font.family: themeObj.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.Bold
                  }
                  Text {
                    textFormat: Text.PlainText
                    text: "Add Service"
                    color: themeObj.foreground
                    font.family: themeObj.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.Medium
                  }
                }

                MouseArea {
                  id: addBtnMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.addDialogVisible = true
                }
              }
            }
          }

          // --- Right Main Content Column ---
          ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // Top search & controls bar
            Rectangle {
              Layout.fillWidth: true
              Layout.preferredHeight: 62
              color: themeObj.background

              Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: themeObj.border
              }

              RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                spacing: 10

                // Search box
                Rectangle {
                  Layout.fillWidth: true
                  Layout.preferredHeight: 38
                  radius: themeObj.radius
                  color: themeObj.surface
                  border.width: searchInput.activeFocus ? 1.5 : 1
                  border.color: searchInput.activeFocus ? themeObj.accent : themeObj.border

                  RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 10
                    spacing: 8

                    Text {
                      textFormat: Text.PlainText
                      text: "/"
                      color: searchInput.activeFocus ? themeObj.accent : themeObj.muted
                      font.family: themeObj.fontFamily
                      font.pixelSize: 13
                      font.weight: Font.Bold
                    }

                    Item {
                      Layout.fillWidth: true
                      Layout.fillHeight: true

                      TextInput {
                        id: searchInput
                        anchors.fill: parent
                        verticalAlignment: TextInput.AlignVCenter
                        color: themeObj.foreground
                        selectionColor: themeObj.accent
                        selectedTextColor: themeObj.accentForeground
                        font.family: themeObj.fontFamily
                        font.pixelSize: 13
                        clip: true
                        onTextEdited: root.setSearch(text)
                        Keys.onReturnPressed: function(event) {
                          root.launchSelected((event.modifiers & Qt.ShiftModifier) !== 0)
                        }
                        Keys.onDownPressed: {
                          keyCatcher.forceActiveFocus()
                          root.clampSelection()
                        }
                        Keys.onEscapePressed: {
                          if (root.searchQuery.length > 0) {
                            root.setSearch("")
                            keyCatcher.forceActiveFocus()
                          } else {
                            root.dismiss()
                          }
                        }
                      }

                      Text {
                        textFormat: Text.PlainText
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: searchInput.text.length === 0
                        text: "Search Google services or keywords..."
                        color: themeObj.muted
                        font.family: themeObj.fontFamily
                        font.pixelSize: 13
                        elide: Text.ElideRight
                      }
                    }

                    // Clear search button
                    Rectangle {
                      visible: root.searchQuery.length > 0
                      Layout.preferredWidth: 22
                      Layout.preferredHeight: 22
                      radius: Math.min(4, themeObj.radius)
                      color: clearMouse.containsMouse ? themeObj.surfaceElevated : "transparent"

                      Text {
                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: "×"
                        color: themeObj.muted
                        font.family: themeObj.fontFamily
                        font.pixelSize: 14
                        font.weight: Font.Bold
                      }

                      MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.setSearch("")
                      }
                    }
                  }
                }

                // Plan filter chip (shown only when a paid Google plan is selected)
                Rectangle {
                  visible: root.hasPaidPlan
                  Layout.preferredHeight: 38
                  Layout.preferredWidth: tierChipRow.implicitWidth + 22
                  radius: themeObj.radius
                  color: root.tierOnly ? themeObj.accent : themeObj.surface
                  border.width: 1
                  border.color: root.tierOnly ? themeObj.accent : themeObj.border

                  RowLayout {
                    id: tierChipRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                      textFormat: Text.PlainText
                      text: "✦"
                      color: root.tierOnly ? themeObj.accentForeground : themeObj.accent
                      font.family: themeObj.fontFamily
                      font.pixelSize: 12
                    }
                    Text {
                      textFormat: Text.PlainText
                      text: root.activePlanInfo.chipLabel
                      color: root.tierOnly ? themeObj.accentForeground : themeObj.foreground
                      font.family: themeObj.fontFamily
                      font.pixelSize: 12
                      font.weight: Font.Medium
                    }
                  }

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      root.toggleTierFilter()
                      keyCatcher.forceActiveFocus()
                    }
                  }
                }

                // Launch mode segmented toggle (Web App vs Tab)
                Rectangle {
                  Layout.preferredHeight: 38
                  Layout.preferredWidth: modeRow.implicitWidth + 6
                  radius: themeObj.radius
                  color: themeObj.surface
                  border.width: 1
                  border.color: themeObj.border

                  RowLayout {
                    id: modeRow
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 2

                    Rectangle {
                      readonly property bool webActive: root.userState.openAsWebApp !== false
                      Layout.fillHeight: true
                      Layout.preferredWidth: webAppLbl.implicitWidth + 16
                      radius: Math.max(0, themeObj.radius - 1)
                      color: webActive ? themeObj.accent : "transparent"

                      Text {
                        id: webAppLbl
                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: "Web App"
                        color: parent.webActive ? themeObj.accentForeground : themeObj.muted
                        font.family: themeObj.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Medium
                      }

                      MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                          root.setLaunchMode(true)
                          keyCatcher.forceActiveFocus()
                        }
                      }
                    }

                    Rectangle {
                      readonly property bool tabActive: root.userState.openAsWebApp === false
                      Layout.fillHeight: true
                      Layout.preferredWidth: tabLbl.implicitWidth + 16
                      radius: Math.max(0, themeObj.radius - 1)
                      color: tabActive ? themeObj.accent : "transparent"

                      Text {
                        id: tabLbl
                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: "Tab"
                        color: parent.tabActive ? themeObj.accentForeground : themeObj.muted
                        font.family: themeObj.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Medium
                      }

                      MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                          root.setLaunchMode(false)
                          keyCatcher.forceActiveFocus()
                        }
                      }
                    }
                  }
                }

                // Shortcuts help button
                Rectangle {
                  Layout.preferredWidth: 38
                  Layout.preferredHeight: 38
                  radius: themeObj.radius
                  color: root.helpVisible ? themeObj.accent : (helpBtnMouse.containsMouse ? themeObj.surfaceElevated : themeObj.surface)
                  border.width: 1
                  border.color: root.helpVisible ? themeObj.accent : themeObj.border

                  Text {
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: "?"
                    color: root.helpVisible ? themeObj.accentForeground : themeObj.foreground
                    font.family: themeObj.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.Bold
                  }

                  MouseArea {
                    id: helpBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      root.helpVisible = !root.helpVisible
                      keyCatcher.forceActiveFocus()
                    }
                  }
                }
              }
            }

            // Inline status / error toast bar
            Rectangle {
              visible: root.statusMessage.length > 0
              Layout.fillWidth: true
              Layout.preferredHeight: 36
              color: root.statusIsError ? Qt.rgba(0.92, 0.26, 0.21, 0.16) : Qt.rgba(themeObj.accent.r, themeObj.accent.g, themeObj.accent.b, 0.14)

              Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: root.statusIsError ? "#EA4335" : themeObj.accent
                opacity: 0.45
              }

              RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 14
                spacing: 8

                Text {
                  textFormat: Text.PlainText
                  Layout.fillWidth: true
                  text: root.statusMessage
                  color: root.statusIsError ? "#FF8A80" : themeObj.foreground
                  font.family: themeObj.fontFamily
                  font.pixelSize: 12
                  font.weight: Font.Medium
                  elide: Text.ElideRight
                }

                Text {
                  textFormat: Text.PlainText
                  text: "×"
                  color: themeObj.muted
                  font.family: themeObj.fontFamily
                  font.pixelSize: 15
                  font.weight: Font.Bold

                  MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.clearStatus()
                  }
                }
              }
            }

            // Active view heading row
            Item {
              Layout.fillWidth: true
              Layout.preferredHeight: 42

              RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                spacing: 10

                Text {
                  textFormat: Text.PlainText
                  text: GhubModel.viewTitle(root.catalog, root.userState, root.activeView)
                  color: themeObj.foreground
                  font.family: themeObj.fontFamily
                  font.pixelSize: 16
                  font.weight: Font.DemiBold
                }

                Text {
                  textFormat: Text.PlainText
                  text: root.formatInt(root.visibleCount) + (root.visibleCount === 1 ? " service" : " services")
                  color: themeObj.muted
                  font.family: themeObj.fontFamily
                  font.pixelSize: 12
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                  visible: root.canUndo
                  Layout.preferredHeight: 26
                  Layout.preferredWidth: undoText.implicitWidth + 16
                  radius: Math.min(4, themeObj.radius)
                  color: undoMouse.containsMouse ? themeObj.surfaceElevated : themeObj.surface
                  border.width: 1
                  border.color: themeObj.border

                  Text {
                    id: undoText
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: "Undo"
                    color: themeObj.muted
                    font.family: themeObj.fontFamily
                    font.pixelSize: 11
                  }

                  MouseArea {
                    id: undoMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.undo()
                  }
                }

                Rectangle {
                  visible: root.canRedo
                  Layout.preferredHeight: 26
                  Layout.preferredWidth: redoText.implicitWidth + 16
                  radius: Math.min(4, themeObj.radius)
                  color: redoMouse.containsMouse ? themeObj.surfaceElevated : themeObj.surface
                  border.width: 1
                  border.color: themeObj.border

                  Text {
                    id: redoText
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: "Redo"
                    color: themeObj.muted
                    font.family: themeObj.fontFamily
                    font.pixelSize: 11
                  }

                  MouseArea {
                    id: redoMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.redo()
                  }
                }
              }
            }

            // Main Services Grid
            Item {
              id: gridArea
              Layout.fillWidth: true
              Layout.fillHeight: true

              GridView {
                id: serviceGrid
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.bottomMargin: 8
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                readonly property int columnCount: Math.max(2, Math.floor(width / 286))
                cellWidth: Math.floor(width / columnCount)
                cellHeight: 150

                model: root.serviceList
                currentIndex: root.selectedIndex

                WheelHandler {
                  target: null
                  onWheel: function(event) {
                    var delta = event.pixelDelta.y || event.angleDelta.y / 120 * serviceGrid.cellHeight * 1.4
                    var bottom = serviceGrid.originY + Math.max(0, serviceGrid.contentHeight - serviceGrid.height)
                    serviceGrid.contentY = Math.max(serviceGrid.originY, Math.min(bottom, serviceGrid.contentY - delta))
                    event.accepted = true
                  }
                }

                delegate: Item {
                  id: cellItem
                  required property var modelData
                  required property int index

                  width: serviceGrid.cellWidth
                  height: serviceGrid.cellHeight

                  ServiceCard {
                    id: svcCard
                    anchors.fill: parent
                    anchors.margins: 6
                    service: cellItem.modelData
                    hubTheme: themeObj
                    selected: cellItem.index === root.selectedIndex
                    openAsWebApp: root.userState.openAsWebApp !== false
                    onActivated: function(forceAltMode) {
                      root.selectedIndex = cellItem.index
                      root.launchService(cellItem.modelData, forceAltMode)
                    }
                    onSelectedRequested: root.selectedIndex = cellItem.index
                    onPinToggled: root.togglePin(cellItem.modelData)
                    onContextRequested: function(cx, cy) {
                      root.selectedIndex = cellItem.index
                      var pt = svcCard.mapToItem(popupContent, cx, cy)
                      root.openContextMenuFor(cellItem.modelData, pt.x, pt.y)
                    }
                  }
                }
              }

              // Empty state
              ColumnLayout {
                visible: root.visibleCount === 0
                anchors.centerIn: parent
                spacing: 12

                Text {
                  textFormat: Text.PlainText
                  Layout.alignment: Qt.AlignHCenter
                  text: root.activeView === "recent" && root.searchQuery.length === 0
                        ? "No recently launched services yet."
                        : "No matching services."
                  color: themeObj.muted
                  font.family: themeObj.fontFamily
                  font.pixelSize: 14
                }

                Rectangle {
                  Layout.alignment: Qt.AlignHCenter
                  Layout.preferredHeight: 34
                  Layout.preferredWidth: resetLbl.implicitWidth + 24
                  radius: themeObj.radius
                  color: themeObj.surfaceElevated
                  border.width: 1
                  border.color: themeObj.accent

                  Text {
                    id: resetLbl
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: "Show all services"
                    color: themeObj.foreground
                    font.family: themeObj.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                  }

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      root.activeView = "all"
                      root.searchQuery = ""
                      root.tierOnly = false
                      root.selectedIndex = 0
                      root.rebuildAll()
                      keyCatcher.forceActiveFocus()
                    }
                  }
                }
              }
            }

            // Bottom Status & Keybind Bar
            Rectangle {
              Layout.fillWidth: true
              Layout.preferredHeight: 32
              color: themeObj.footerBg

              Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: 1
                color: themeObj.border
              }

              RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 12

                Text {
                  textFormat: Text.PlainText
                  text: root.hasPaidPlan
                        ? (root.formatInt(root.countStats.total) + " total · "
                           + root.formatInt(root.countStats.tier) + " " + root.activePlanInfo.statusLabel + " · "
                           + root.formatInt(root.countStats.pinned) + " pinned")
                        : (root.formatInt(root.countStats.total) + " total · "
                           + root.formatInt(root.countStats.pinned) + " pinned")
                  color: themeObj.muted
                  font.family: themeObj.fontFamily
                  font.pixelSize: 11
                }

                Item { Layout.fillWidth: true }

                Text {
                  textFormat: Text.PlainText
                  text: "/ Search  ·  Space Launch  ·  Shift+↵ Tab  ·  P Pin  ·  N Add  ·  ? Help  ·  Esc Close"
                  color: themeObj.muted
                  font.family: themeObj.fontFamily
                  font.pixelSize: 11
                  elide: Text.ElideLeft
                }
              }
            }
          }
        }

        // Subscription Plan Selector Popover
        Item {
          visible: root.planMenuVisible
          anchors.fill: parent
          z: 18

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: root.planMenuVisible = false
          }

          Rectangle {
            x: 14
            y: 58
            width: 274
            height: planCol.implicitHeight + 16
            radius: themeObj.radius
            color: themeObj.surfaceElevated
            border.width: 1
            border.color: themeObj.border

            MouseArea { anchors.fill: parent }

            ColumnLayout {
              id: planCol
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.margins: 8
              spacing: 4

              Text {
                textFormat: Text.PlainText
                Layout.leftMargin: 8
                Layout.topMargin: 2
                Layout.bottomMargin: 2
                text: "GOOGLE PLAN"
                color: themeObj.muted
                font.family: themeObj.fontFamily
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 1.0
              }

              Repeater {
                model: GhubModel.PLAN_PROFILES

                delegate: Rectangle {
                  required property var modelData
                  readonly property bool active: root.activePlan === modelData.id

                  Layout.fillWidth: true
                  Layout.preferredHeight: 46
                  radius: Math.min(6, themeObj.radius)
                  color: active ? themeObj.surface : (planRowMouse.containsMouse ? themeObj.surface : "transparent")
                  border.width: active ? 1 : 0
                  border.color: themeObj.accent

                  RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    ColumnLayout {
                      Layout.fillWidth: true
                      spacing: 1

                      Text {
                        textFormat: Text.PlainText
                        Layout.fillWidth: true
                        text: modelData.label
                        color: active ? themeObj.accent : themeObj.foreground
                        font.family: themeObj.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                      }

                      Text {
                        textFormat: Text.PlainText
                        Layout.fillWidth: true
                        text: modelData.desc
                        color: themeObj.muted
                        font.family: themeObj.fontFamily
                        font.pixelSize: 10
                        elide: Text.ElideRight
                      }
                    }

                    Text {
                      textFormat: Text.PlainText
                      visible: active
                      text: "✓"
                      color: themeObj.accent
                      font.family: themeObj.fontFamily
                      font.pixelSize: 13
                      font.weight: Font.Bold
                    }
                  }

                  MouseArea {
                    id: planRowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setPlan(modelData.id)
                  }
                }
              }
            }
          }
        }

        // Right-click Context Menu
        Item {
          visible: root.contextMenuVisible && root.contextService !== null
          anchors.fill: parent
          z: 20

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: root.contextMenuVisible = false
          }

          Rectangle {
            x: root.contextX
            y: root.contextY
            width: 210
            height: ctxCol.implicitHeight + 12
            radius: themeObj.radius
            color: themeObj.surfaceElevated
            border.width: 1
            border.color: themeObj.border

            ColumnLayout {
              id: ctxCol
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.margins: 6
              spacing: 2

              component CtxAction: Rectangle {
                property string label: ""
                property bool danger: false
                signal triggered()

                Layout.fillWidth: true
                Layout.preferredHeight: 32
                radius: Math.min(4, themeObj.radius)
                color: ctxActMouse.containsMouse ? themeObj.surface : "transparent"

                Text {
                  textFormat: Text.PlainText
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.left: parent.left
                  anchors.leftMargin: 10
                  anchors.right: parent.right
                  anchors.rightMargin: 10
                  text: parent.label
                  color: parent.danger ? "#FF8A80" : themeObj.foreground
                  font.family: themeObj.fontFamily
                  font.pixelSize: 12
                  elide: Text.ElideRight
                }

                MouseArea {
                  id: ctxActMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    root.contextMenuVisible = false
                    parent.triggered()
                  }
                }
              }

              CtxAction {
                label: root.contextService && root.contextService.kind === "web"
                       ? "Open as Web App"
                       : "Launch"
                onTriggered: if (root.contextService) root.launchService(root.contextService, root.userState.openAsWebApp === false)
              }

              CtxAction {
                visible: root.contextService !== null && root.contextService.kind === "web"
                label: "Open in Browser Tab"
                onTriggered: if (root.contextService) root.launchService(root.contextService, root.userState.openAsWebApp !== false)
              }

              CtxAction {
                label: root.contextService && root.contextService.pinned
                       ? "Unpin Service"
                       : "Pin Service"
                onTriggered: if (root.contextService) root.togglePin(root.contextService)
              }

              CtxAction {
                label: root.contextService && root.contextService.kind === "web"
                       ? "Copy URL"
                       : "Copy Command"
                onTriggered: if (root.contextService) root.copyTarget(root.contextService)
              }

              Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: themeObj.border
              }

              CtxAction {
                danger: true
                label: root.contextService && root.contextService.custom
                       ? "Remove Custom Service"
                       : "Hide Service"
                onTriggered: if (root.contextService) root.removeOrHide(root.contextService)
              }
            }
          }
        }

        HelpOverlay {
          anchors.fill: parent
          z: 30
          visible: root.helpVisible
          hubTheme: themeObj
          onCloseRequested: {
            root.helpVisible = false
            keyCatcher.forceActiveFocus()
          }
        }

        AddServiceDialog {
          anchors.fill: parent
          z: 40
          visible: root.addDialogVisible
          hubTheme: themeObj
          categories: root.catalog.categories || []
          planLabel: root.hasPaidPlan ? (root.activePlanInfo.statusLabel + " Perk") : "Plan Perk"
          onCloseRequested: {
            root.addDialogVisible = false
            keyCatcher.forceActiveFocus()
          }
          onSubmitted: function(name, target, category, description, kind, planPerk, planNote) {
            root.addCustomService(name, target, category, description, kind, planPerk, planNote)
          }
        }
      }
    }
  }
}
