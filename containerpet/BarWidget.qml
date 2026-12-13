import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "lizardoboi.containerpet"

  readonly property int refreshSec: Math.max(2, Number(setting("refreshSec", 5)))
  readonly property int hungryMinutes: Math.max(1, Number(setting("hungryMinutes", 10)))
  readonly property int hungryMs: hungryMinutes * 60000

  // Containers as reported by collect.sh: { name, state, status, image }.
  property var containers: []
  property string runtime: ""
  property bool daemon: false
  property bool loaded: false
  property bool popupOpen: false
  property bool busy: false
  property string statusText: ""
  // name -> ms timestamp when it first went bad, and names already scolded.
  property var badSince: ({})
  property var notified: ({})

  readonly property color panelText: Commons.Color.popups.text
  readonly property color panelMuted: Qt.rgba(panelText.r, panelText.g, panelText.b, 0.62)
  readonly property color panelBad: Commons.Color.urgent
  readonly property color panelAccent: Commons.Color.accent

  readonly property string helperPath: {
    var url = String(Qt.resolvedUrl("collect.sh"))
    if (url.indexOf("file://") === 0) url = url.substring(7)
    try { return decodeURIComponent(url) } catch (e) { return url }
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property int runningCount: {
    var n = 0
    for (var i = 0; i < containers.length; i++) {
      if (String(containers[i].state) === "running") n++
    }
    return n
  }

  readonly property int badCount: {
    var n = 0
    for (var i = 0; i < containers.length; i++) {
      if (isBad(containers[i])) n++
    }
    return n
  }

  readonly property bool starving: {
    var now = Date.now()
    for (var key in badSince) {
      if (now - Number(badSince[key]) >= hungryMs) return true
    }
    return false
  }

  readonly property bool feedEnabled: root.loaded && root.daemon && root.badCount > 0 && !root.busy

  // Published TCP ports that speak something other than HTTP(S); those get no
  // service link. A deliberately small blocklist, everything else is offered.
  readonly property var nonWebPorts: [22, 25, 53, 1883, 2379, 2380, 3306, 5432, 5672, 6379, 6443, 9092, 9093, 9042, 10250, 11211, 27017]

  // Every container that publishes a clickable web service.
  readonly property var services: {
    var out = []
    for (var i = 0; i < root.containers.length; i++) {
      var c = root.containers[i]
      var port = root.webPort(c)
      if (!port) continue
      out.push({ name: String(c.name), port: port.port, url: root.serviceUrl(c) })
    }
    return out
  }

  readonly property string face: {
    if (!root.loaded) return "(・_・)"
    if (root.runtime === "none" || !root.daemon) return "(×_×)"
    if (root.containers.length === 0) return "(－_－)"
    if (root.badCount > 0) return root.starving ? "(x_x)" : "(¬_¬)"
    if (root.runningCount === 0) return "(－_－)"
    return "(◕‿◕)"
  }

  function num(value) {
    return Commons.I18n.formatNumber(Number(value))
  }

  function exitCode(c) {
    var match = /Exited \((\d+)\)/i.exec(String(c.status || ""))
    return match ? Number(match[1]) : -1
  }

  function isBad(c) {
    if (!c) return false
    var state = String(c.state || "")
    var status = String(c.status || "").toLowerCase()
    if (state === "restarting" || state === "dead" || state === "paused") return true
    if (status.indexOf("unhealthy") >= 0) return true
    if (state === "exited" && exitCode(c) > 0) return true
    // Podman keeps a crash loop in state "running" and only exposes the churn
    // through its restart count: bad while it is still flapping (a restart in
    // the last two minutes), not forever after one old hiccup.
    var restarts = Number(c.restarts || 0)
    var startedAt = Number(c.startedAt || 0)
    if (restarts > 0 && startedAt > 0 && Date.now() / 1000 - startedAt < 120) return true
    return false
  }

  function badList() {
    var rows = []
    for (var i = 0; i < root.containers.length; i++) {
      if (root.isBad(root.containers[i])) rows.push(root.containers[i])
    }
    return rows
  }

  function esc(value) {
    return String(value).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
  }

  function shq(value) {
    return "'" + String(value).replace(/'/g, "'\\''") + "'"
  }

  // PopupCard asks the owner to close itself; without this it would reset its
  // own bound `open` property and never open again.
  function close() {
    root.popupOpen = false
  }

  function webPort(c) {
    var ports = c && c.ports ? c.ports : []
    for (var i = 0; i < ports.length; i++) {
      var p = ports[i]
      if (String(p.protocol || "tcp") !== "tcp") continue
      var hostPort = Number(p.host_port || 0)
      if (!hostPort) continue
      var containerPort = Number(p.container_port || 0)
      if (root.nonWebPorts.indexOf(hostPort) >= 0) continue
      if (containerPort > 0 && root.nonWebPorts.indexOf(containerPort) >= 0) continue
      return { host: String(p.host_ip || ""), port: hostPort }
    }
    return null
  }

  function serviceUrl(c) {
    var port = root.webPort(c)
    if (!port) return ""
    var host = port.host
    if (host === "" || host === "0.0.0.0" || host === "::" || host === "[::]") host = "127.0.0.1"
    return "http://" + host + ":" + port.port
  }

  function openUrl(url) {
    if (!url || !root.bar) return
    root.bar.run("omarchy-launch-browser " + shq(url))
  }

  function runtimeLabel() {
    return root.runtime === "" || root.runtime === "none" ? strings.t("runtime.none") : root.runtime
  }

  function moodText() {
    if (!root.loaded) return strings.t("mood.loading")
    if (root.runtime === "none") return strings.t("mood.noruntime")
    if (!root.daemon) return strings.t("mood.offline")
    if (root.containers.length === 0) return strings.t("mood.empty")
    if (root.badCount > 0) {
      if (root.starving) {
        return strings.tn("mood.starving", root.badCount).arg(num(root.badCount)).arg(num(root.hungryMinutes))
      }
      return strings.tn("mood.sick", root.badCount).arg(num(root.badCount))
    }
    if (root.runningCount === 0) return strings.t("mood.sleeping")
    return strings.tn("mood.happy", root.runningCount).arg(num(root.runningCount))
  }

  function tooltipText() {
    var lines = [strings.t("title") + " · " + runtimeLabel()]
    lines.push(root.moodText())
    var rows = root.badList()
    for (var i = 0; i < rows.length && i < 3; i++) {
      lines.push("• " + esc(rows[i].name) + " — " + esc(rows[i].status))
    }
    lines.push(strings.t("tooltip.hint"))
    return lines.join("\n")
  }

  function poll() {
    if (listProc.running) return
    listProc.running = true
  }

  function applyState(raw) {
    var data
    try { data = JSON.parse(String(raw || "{}")) } catch (e) { return }
    var list = Array.isArray(data.containers) ? data.containers.slice(0, 40) : []
    root.runtime = typeof data.runtime === "string" ? data.runtime : ""
    root.daemon = data.daemon === true
    root.loaded = true
    list.sort(function (a, b) {
      function rank(c) {
        if (root.isBad(c)) return 0
        return String(c.state) === "running" ? 1 : 2
      }
      var diff = rank(a) - rank(b)
      if (diff !== 0) return diff
      return String(a.name).localeCompare(String(b.name))
    })
    root.containers = list
    root.trackHunger(list)
  }

  // Remember how long each sick container has been sick, and scold once per episode.
  function trackHunger(list) {
    var now = Date.now()
    var since = {}
    var keep = {}
    for (var i = 0; i < list.length; i++) {
      var c = list[i]
      if (!root.isBad(c)) continue
      var started = root.badSince[c.name] ? Number(root.badSince[c.name]) : now
      since[c.name] = started
      if (root.notified[c.name]) {
        keep[c.name] = true
      } else if (now - started >= root.hungryMs) {
        keep[c.name] = true
        root.notifyHungry(c.name)
      }
    }
    root.badSince = since
    root.notified = keep
  }

  function notifyHungry(name) {
    if (!root.bar) return
    var body = strings.t("notify.hungry").arg(name).arg(num(root.hungryMinutes))
    root.bar.run("omarchy-notification-send " + shq(strings.t("title")) + " " + shq(body))
  }

  function bin() {
    return root.runtime === "docker" || root.runtime === "podman" ? root.runtime : ""
  }

  function known(name) {
    for (var i = 0; i < root.containers.length; i++) {
      if (root.containers[i].name === name) return true
    }
    return false
  }

  function act(action, name) {
    if (root.busy || !root.known(name) || root.bin() === "") return
    root.busy = true
    root.statusText = action === "start" ? strings.t("status.starting").arg(name)
      : action === "stop" ? strings.t("status.stopping").arg(name)
      : strings.t("status.restarting").arg(name)
    actionProc.command = [root.bin(), action, name]
    actionProc.running = true
  }

  // The fun button: restart every sick container at once.
  function feed() {
    if (root.busy || root.bin() === "") return
    var names = []
    var rows = root.badList()
    for (var i = 0; i < rows.length; i++) names.push(rows[i].name)
    if (names.length === 0) {
      root.statusText = strings.t("status.allFull")
      return
    }
    root.busy = true
    root.statusText = strings.tn("status.fed", names.length).arg(num(names.length))
    actionProc.command = [root.bin(), "restart"].concat(names)
    actionProc.running = true
  }

  Process {
    id: listProc
    command: ["bash", root.helperPath]
    stdout: StdioCollector {
      onStreamFinished: root.applyState(text)
    }
    stderr: StdioCollector {
      onStreamFinished: {
        var err = String(text || "").trim()
        if (err !== "" && !root.busy) root.statusText = err
      }
    }
  }

  Process {
    id: actionProc
    stdout: StdioCollector {
      onStreamFinished: {
        var out = String(text || "").trim()
        if (out !== "") root.statusText = out
      }
    }
    stderr: StdioCollector {
      onStreamFinished: {
        var err = String(text || "").trim()
        if (err !== "") root.statusText = err
      }
    }
    onExited: {
      root.busy = false
      root.poll()
    }
  }

  Timer {
    interval: root.popupOpen ? 2000 : root.refreshSec * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.poll()
  }

  onPopupOpenChanged: {
    if (popupOpen) {
      if (root.bar) root.bar.hideTooltip(barMouse)
      statusText = ""
      poll()
    }
  }

  IpcHandler {
    target: "lizardoboi.containerpet"
    function toggle(): void { root.popupOpen = !root.popupOpen }
    function open(): void { root.popupOpen = true }
    function refresh(): void { root.poll() }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.face
    tooltipText: root.tooltipText()
    active: root.loaded && (root.badCount > 0 || !root.daemon)
    activeColor: Commons.Color.urgent
    // The bar's click routing is bypassed on purpose: WidgetButton reports a
    // press through the bar, and a press-time popup loses its focus grab. The
    // overlay below fires on release, which is what PopupCard expects.
    pressable: false
  }

  MouseArea {
    id: barMouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    property bool tooltipHovered: containsMouse

    onEntered: if (root.bar) root.bar.showTooltip(barMouse, root.tooltipText())
    onExited: if (root.bar) root.bar.hideTooltip(barMouse)

    onClicked: function (mouse) {
      if (root.bar) root.bar.hideTooltip(barMouse)
      if (mouse.button === Qt.RightButton) root.poll()
      else root.popupOpen = !root.popupOpen
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(340))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      anchors.fill: parent
      spacing: Style.space(8)

      Row {
        width: parent.width
        spacing: Style.space(8)

        Text {
          id: faceText
          textFormat: Text.PlainText
          text: root.face
          color: root.badCount > 0 || !root.daemon ? root.panelBad : root.panelText
          font.family: Style.font.family
          font.pixelSize: Style.font.title
          font.bold: true
        }

        Column {
          width: parent.width - faceText.width - parent.spacing
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(1)

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: strings.t("title") + " · " + root.runtimeLabel()
            color: root.panelText
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.bold: true
            elide: Text.ElideRight
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.moodText()
            color: root.panelMuted
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
          }
        }
      }

      Text {
        width: parent.width
        textFormat: Text.PlainText
        text: strings.t("stats.summary").arg(num(root.runningCount)).arg(num(root.badCount)).arg(num(Math.max(0, root.containers.length - root.runningCount)))
        color: root.panelMuted
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        elide: Text.ElideRight
      }

      Flow {
        id: servicesFlow
        width: parent.width
        spacing: Style.space(6)
        visible: root.services.length > 0

        Repeater {
          model: root.services

          delegate: Rectangle {
            id: chip

            width: Math.min(chipText.implicitWidth + Style.space(16), servicesFlow.width * 0.48)
            height: Style.space(24)
            radius: Style.space(5)
            color: Qt.rgba(root.panelAccent.r, root.panelAccent.g, root.panelAccent.b, chipMouse.containsMouse ? 0.22 : 0.10)
            border.width: 1
            border.color: Qt.rgba(root.panelAccent.r, root.panelAccent.g, root.panelAccent.b, 0.35)

            Text {
              id: chipText
              anchors.left: parent.left
              anchors.leftMargin: Style.space(8)
              anchors.right: parent.right
              anchors.rightMargin: Style.space(8)
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: String(modelData.name) + " · :" + modelData.port
              color: root.panelAccent
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
            }

            MouseArea {
              id: chipMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.openUrl(String(modelData.url))
            }
          }
        }
      }

      Rectangle {
        width: parent.width
        height: 1
        color: Commons.Color.popups.border
      }

      Flickable {
        id: listFlick
        width: parent.width
        height: Math.min(listColumn.implicitHeight, Style.space(210))
        contentHeight: listColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        visible: root.containers.length > 0
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
          id: listColumn
          width: listFlick.width
          spacing: Style.space(2)

          Repeater {
            model: root.containers

            delegate: Rectangle {
              id: row

              readonly property bool bad: root.isBad(modelData)
              readonly property bool running: String(modelData.state) === "running"

              width: listColumn.width
              height: Style.space(30)
              radius: Style.space(5)
              color: rowMouse.containsMouse ? Qt.rgba(root.panelText.r, root.panelText.g, root.panelText.b, 0.07) : "transparent"

              MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
              }

              Rectangle {
                id: stateDot
                width: Style.space(6)
                height: width
                radius: width / 2
                anchors.left: parent.left
                anchors.leftMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                color: row.bad ? root.panelBad
                  : row.running ? root.panelAccent
                  : Qt.rgba(root.panelText.r, root.panelText.g, root.panelText.b, 0.35)
              }

              Text {
                id: nameText
                width: Math.min(Style.space(120), row.width * 0.38)
                anchors.left: stateDot.right
                anchors.leftMargin: Style.space(7)
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: String(modelData.name)
                color: root.panelText
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                elide: Text.ElideMiddle
              }

              Row {
                id: actions
                anchors.right: parent.right
                anchors.rightMargin: Style.space(3)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(1)

                GlyphButton {
                  glyph: row.running ? "󰓛" : "󰐌"
                  hint: row.running ? strings.t("action.stop") : strings.t("action.start")
                  actionEnabled: !root.busy
                  onClicked: root.act(row.running ? "stop" : "start", modelData.name)
                }

                GlyphButton {
                  glyph: "󰑐"
                  hint: strings.t("action.restart")
                  actionEnabled: !root.busy
                  onClicked: root.act("restart", modelData.name)
                }
              }

              Text {
                anchors.left: nameText.right
                anchors.leftMargin: Style.space(6)
                anchors.right: actions.left
                anchors.rightMargin: Style.space(6)
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: String(modelData.status || "")
                color: root.panelMuted
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                elide: Text.ElideRight
              }
            }
          }
        }
      }

      Text {
        width: parent.width
        visible: root.statusText !== ""
        textFormat: Text.PlainText
        text: root.statusText
        color: root.panelMuted
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        elide: Text.ElideRight
      }

      Row {
        width: parent.width
        spacing: Style.space(6)

        Rectangle {
          width: (parent.width - parent.spacing) / 2
          height: Style.space(28)
          radius: Style.space(5)
          color: root.feedEnabled ? root.panelAccent : "transparent"
          border.color: Commons.Color.popups.border
          border.width: 1
          opacity: root.feedEnabled ? 1 : 0.45

          Row {
            anchors.centerIn: parent
            spacing: Style.space(4)

            Text {
              text: "󱐟"
              color: root.feedEnabled ? Commons.Color.popups.background : root.panelMuted
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }

            Text {
              textFormat: Text.PlainText
              text: strings.t("action.feed") + (root.badCount > 0 ? " · " + num(root.badCount) : "")
              color: root.feedEnabled ? Commons.Color.popups.background : root.panelMuted
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }
          }

          MouseArea {
            anchors.fill: parent
            enabled: root.feedEnabled
            cursorShape: Qt.PointingHandCursor
            onClicked: root.feed()
          }
        }

        Rectangle {
          width: (parent.width - parent.spacing) / 2
          height: Style.space(28)
          radius: Style.space(5)
          color: "transparent"
          border.color: Commons.Color.popups.border
          border.width: 1

          Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: strings.t("action.refresh")
            color: root.panelText
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              root.statusText = ""
              root.poll()
            }
          }
        }
      }
    }
  }

  component GlyphButton: Rectangle {
    id: glyphButton
    property string glyph: ""
    property string hint: ""
    property bool actionEnabled: true
    signal clicked()

    width: Style.space(22)
    height: width
    radius: Style.space(4)
    color: buttonMouse.containsMouse && actionEnabled
      ? Qt.rgba(root.panelAccent.r, root.panelAccent.g, root.panelAccent.b, 0.16)
      : "transparent"
    opacity: actionEnabled ? 1 : 0.35

    Text {
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: glyphButton.glyph
      color: glyphButton.actionEnabled ? root.panelText : root.panelMuted
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }

    MouseArea {
      id: buttonMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: if (glyphButton.actionEnabled) glyphButton.clicked()
    }

    ToolTip.visible: buttonMouse.containsMouse && glyphButton.hint !== ""
    ToolTip.text: glyphButton.hint
    ToolTip.delay: 500
  }
}
