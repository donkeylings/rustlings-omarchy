import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui
import "Puzzles.js" as Puzzles
import "Progress.js" as Progress

BarWidget {
  id: root
  moduleName: "community.rustling"

  property date today: new Date()
  readonly property string level: Puzzles.puzzles[setting("level", "beginner")]
    ? setting("level", "beginner") : "beginner"
  readonly property string mode: level === "rustlings" || setting("mode", "daily") === "path" ? "path" : "daily"
  readonly property string puzzleId: setting("puzzleId", "")

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    target.bar = root.bar
    target.settings = root.settings
    target.anchorItem = button
    target.hostWidget = root
  }

  function setSelection(nextLevel, nextMode, nextPuzzleId) {
    if (!Puzzles.puzzles[nextLevel] || (nextMode !== "daily" && nextMode !== "path")) return false
    if (nextLevel === "rustlings") nextMode = "path"
    // Close the built-in editor first so its text is saved to the current
    // level's project, not written into the next level's project.
    var panel = panelLoader.item
    if (panel && !panel.canSwitchPuzzle()) return false
    if (panel && panel.editorOpen && !panel.leaveEditor()) return false
    var chosenId = nextPuzzleId || ""
    if (nextMode === "path" && chosenId === "")
      chosenId = Progress.selected(Puzzles.puzzles[nextLevel], "", panel ? panel.progress : {}).id
    var entry = { id: root.moduleName, level: nextLevel, mode: nextMode, puzzleId: chosenId }
    root.settings = entry
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
    injectPanel()
    return true
  }

  function setLevel(next) {
    if (!Puzzles.puzzles[next] || next === root.level) return
    setSelection(next, next === "rustlings" ? "path" : mode, "")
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
