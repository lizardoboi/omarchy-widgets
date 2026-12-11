import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "lizardoboi.zapret"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool zapretOn: false
  property bool busy: false
  property bool installed: true
  property string lastUpdate: ""

  readonly property string home: Quickshell.env("HOME")
  readonly property string ctl: home + "/.local/bin/zapret-ctl"
  readonly property string stampPath: home + "/.cache/zapret-widget/last-update"

  readonly property string tip: {
    if (!root.installed)
      return strings.t("tooltip.missing");
    var s = root.busy ? strings.t("tooltip.busy")
                      : (root.zapretOn ? strings.t("tooltip.on") : strings.t("tooltip.off"));
    if (root.lastUpdate !== "")
      s += " · " + strings.t("tooltip.updated").arg(root.lastUpdate);
    return s + "\n" + strings.t("tooltip.hint");
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  function refreshStatus() {
    if (!statusProc.running) statusProc.running = true;
  }

  function toggle() {
    if (root.busy) return;
    root.busy = true;
    actionProc.command = [root.ctl, "toggle"];
    actionProc.running = true;
  }

  function runUpdate() {
    if (root.busy) return;
    root.busy = true;
    actionProc.command = [root.ctl, "update", "--notify"];
    actionProc.running = true;
  }

  FileView {
    path: root.stampPath
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.lastUpdate = String(text() || "").trim()
    onLoadFailed: root.lastUpdate = ""
  }

  Timer {
    interval: 10000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refreshStatus()
  }

  Process {
    id: statusProc
    command: [root.ctl, "status"]
    stdout: StdioCollector {
      onStreamFinished: {
        const value = String(text || "").trim();
        root.installed = value !== "" && value !== "missing";
        root.zapretOn = value === "active" || value === "activating";
      }
    }
  }

  Process {
    id: actionProc
    stdout: StdioCollector {
      onStreamFinished: {
        root.busy = false;
        root.refreshStatus();
      }
    }
    stderr: StdioCollector {
      onStreamFinished: root.busy = false
    }
    onExited: {
      root.busy = false;
      root.refreshStatus();
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    pressable: false
    text: "\u{F05C3}"
    tooltipText: root.tip
    active: root.zapretOn
    opacity: root.busy ? 0.5 : 1
  }

  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: function (mouse) {
      if (mouse.button === Qt.RightButton) {
        root.runUpdate();
      } else {
        root.toggle();
      }
    }
  }
}
