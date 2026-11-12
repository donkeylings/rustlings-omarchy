import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui
import "Puzzles.js" as Puzzles

BarWidget {
  id: root
  moduleName: "community.rustling"

  property date today: new Date()
  readonly property string level: Puzzles.puzzles[setting("level", "beginner")]
    ? setting("level", "beginner") : "beginner"
  readonly property var puzzle: Puzzles.puzzleFor(today, level)

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    target.bar = root.bar
    target.settings = root.settings
    target.anchorItem = button
    target.hostWidget = root
  }

  function setLevel(next) {
    if (!Puzzles.puzzles[next] || next === root.level) return
    // Close the built-in editor first so its text is saved to the current
    // level's project, not written into the next level's project.
    var panel = panelLoader.item
    if (panel && panel.editorOpen && !panel.leaveEditor()) return
    var entry = { id: root.moduleName, level: next }
    root.settings = entry
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
    injectPanel()
  }

  readonly property bool opened: panelLoader.item ? panelLoader.item.opened : false
  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing : false
  function open() { if (panelLoader.item) panelLoader.item.open() }
  function close() { if (panelLoader.item) panelLoader.item.close() }
  function toggle() { if (panelLoader.item) panelLoader.item.toggle() }
  function closeForPopoutSwitch() { if (panelLoader.item) panelLoader.item.closeForPopoutSwitch() }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight
  onBarChanged: injectPanel()
  onSettingsChanged: injectPanel()

  Timer {
    interval: 60000
    running: true
    repeat: true
    onTriggered: root.today = new Date()
  }

  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: { root.injectPanel(); Qt.callLater(root.injectPanel) }
  }

  IpcHandler {
    target: "community.rustling"
    function open(): void { root.open() }
    function close(): void { root.close() }
    function toggle(): void { root.toggle() }
    function setLevel(level: string): void { root.setLevel(level) }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: ""
    slotSize: Style.bar.statusSlot
    tooltipText: "Rustling"
    onPressed: root.toggle()
  }
}
