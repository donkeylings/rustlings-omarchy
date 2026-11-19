import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "RustSyntax.js" as RustSyntax
import "EditorSource.js" as EditorSource

Panel {
  id: root
  moduleName: "community.rustling"
  manageIpc: false
  property var anchorItem: null
  property var hostWidget: null
  readonly property var barIdentity: hostWidget || root
  property var catalog: ({exercises: [], completed: [], conflicts: []})
  property bool editorOpen: false
  property bool openingEditor: false
  property bool hintShown: false
  property bool solutionShown: false
  property string solutionText: ""
  property string hiddenTests: ""
  property string savedText: ""
  property string highlightedHtml: ""
  property string lineNumberText: ""
  property string runOutput: ""
  property string runStatus: ""
  property bool saveConfirmed: false
  property string saveError: ""
  property bool pendingRefresh: false
  property bool lspReady: false
  property string lspStatus: ""
  property var completions: []
  property int completionSeq: 0
  property int selectedCompletion: 0
  readonly property bool lightCodeTheme: Commons.Color.background.hslLightness > 0.5
  readonly property var syntaxColors: ({
    keyword: lightCodeTheme ? "#5b21b6" : "#c4b5fd",
    type: lightCodeTheme ? "#1d4ed8" : "#93c5fd",
    string: lightCodeTheme ? "#166534" : "#86efac",
    number: lightCodeTheme ? "#9a3412" : "#fdba74",
    comment: lightCodeTheme ? "#596170" : "#9ca3af",
    macro: lightCodeTheme ? "#92400e" : "#fbbf24"
  })
  readonly property string dataPath: Quickshell.env("HOME") + "/.local/share/rustling"
  readonly property string workPath: dataPath + "/rustlings"
  readonly property string wrapperPath: Qt.resolvedUrl("rustlings_wrapper.py").toString().replace(/^file:\/\//, "")
  readonly property string bridgePath: Qt.resolvedUrl("lsp_bridge.py").toString().replace(/^file:\/\//, "")
  readonly property var exercises: catalog.exercises || []
  readonly property var completed: catalog.completed || []
  readonly property string selectedId: hostWidget ? hostWidget.exerciseId : ""
  readonly property var exercise: {
    for (var i = 0; i < exercises.length; i++) if (exercises[i].id === selectedId) return exercises[i]
    for (var j = 0; j < exercises.length; j++) if (completed.indexOf(exercises[j].id) < 0) return exercises[j]
    return exercises.length ? exercises[0] : null
  }
  readonly property bool exerciseComplete: exercise && completed.indexOf(exercise.id) >= 0
  readonly property var nextExercise: {
    if (!exercise) return null
    var start = exercises.indexOf(exercise)
    for (var i = start + 1; i < exercises.length; i++)
      if (completed.indexOf(exercises[i].id) < 0) return exercises[i]
    for (var j = 0; j < start; j++)
      if (completed.indexOf(exercises[j].id) < 0) return exercises[j]
    return null
  }

  FileView {
    id: statusFile
    path: root.dataPath + "/rustlings-status.json"
    watchChanges: true
    printErrors: false
    onLoaded: {
      try { root.catalog = JSON.parse(text()) }
      catch (e) { root.runStatus = "Could not read the Rustlings catalog." }
    }
  }
  FileView {
    id: sourceFile
    path: root.exercise ? root.workPath + "/" + root.exercise.path : ""
    watchChanges: false
    printErrors: false
    atomicWrites: true
    blockWrites: true
    onSaved: root.saveConfirmed = true
    onSaveFailed: root.saveError = "Could not save the exercise."
    onLoaded: {
      if (!root.openingEditor || !root.exercise) return
      var parts = EditorSource.splitRustlings(text(), root.exercise.test)
      root.savedText = parts.source
      root.hiddenTests = parts.hiddenTests
      editor.text = parts.source
      editor.cursorPosition = 0
      root.editorOpen = true
      root.openingEditor = false
      root.startLsp()
      Qt.callLater(function() { editor.forceActiveFocus() })
    }
    onLoadFailed: if (root.openingEditor) { root.openingEditor = false; root.runStatus = "Could not open the exercise file." }
  }
  FileView {
    id: solutionFile
    path: root.exercise ? root.workPath + "/" + root.exercise.solution : ""
    watchChanges: false
    printErrors: false
    onLoaded: root.solutionText = text()
    onLoadFailed: root.solutionText = "Reference solution unavailable."
  }

  Component.onCompleted: { ensureProc.command = ["python3", wrapperPath, "ensure"]; ensureProc.running = true }
  onSyntaxColorsChanged: codeHighlightTimer.restart()
  onExerciseChanged: { hintShown = false; solutionShown = false; solutionText = "" }

  IpcHandler {
    target: "community.rustling.editor"
    function show(): void { root.open(); root.openEditor() }
    function hide(): void { root.leaveEditor(); root.close() }
    function runTests(): void { root.runTests() }
  }
  function open() {
    controller.show()
    pendingRefresh = true
    refreshIfReady()
  }
  function refreshIfReady() {
    if (!pendingRefresh || ensureProc.running || updateProc.running || editorOpen || openingEditor) return
    pendingRefresh = false
    runStatus = "Checking Rustlings updates…"
    updateProc.command = ["python3", wrapperPath, "refresh"]
    updateProc.running = true
  }
  function close() { if (leaveEditor()) controller.hide() }
  function toggle() { opened ? close() : open() }
  function selectExercise(id) {
    if (testProc.running || ensureProc.running || updateProc.running || openingEditor) return false
    if (editorOpen && !leaveEditor()) return false
    runOutput = ""; runStatus = ""
    return true
  }
  function nextChallenge() { if (nextExercise && hostWidget) hostWidget.selectExercise(nextExercise.id) }
  function openEditor() {
    if (!exercise || openingEditor || editorOpen || updateProc.running || ensureProc.running) return
    openingEditor = true
    sourceFile.reload()
  }
  function leaveEditor() {
    if (!editorOpen) return true
    if (!saveEditor()) return false
    stopLsp()
    editorOpen = false
    return true
  }
  function saveEditor() {
    if (!editorOpen || editor.text === savedText) return true
    saveError = ""; saveConfirmed = false
    var fullText = EditorSource.join(editor.text, hiddenTests)
    if (sourceFile.text() === fullText) { sourceFile.reload(); sourceFile.waitForJob() }
    sourceFile.setText(fullText)
    sourceFile.waitForJob()
    if (!saveConfirmed || saveError !== "") {
      runStatus = "Could not save the exercise."
      return false
    }
    savedText = editor.text
    return true
  }
  function runTests() {
    if (!exercise || !editorOpen || testProc.running || !saveEditor()) return
    runOutput = ""; runStatus = "Running Rustlings check…"
    testProc.command = ["python3", wrapperPath, "run", exercise.id]
    testProc.running = true
  }
  function showSolution() {
    solutionShown = !solutionShown
    if (solutionShown) solutionFile.reload()
  }
  function launch() {
    if (!exercise || !saveEditor() || launchProc.running) return
    launchProc.command = ["code", "--new-window", workPath, workPath + "/" + exercise.path]
    launchProc.running = true
  }
  function startLsp() {
    if (!exercise || bridgeProc.running) return
    lspReady = false; lspStatus = "Analyzing…"
    bridgeProc.command = ["python3", bridgePath, workPath, exercise.path]
    bridgeProc.running = true
  }
  function stopLsp() {
    completionTimer.stop(); completions = []; lspReady = false
    if (bridgeProc.running) bridgeProc.write('{"cmd":"shutdown"}\n')
  }
  function handleLspLine(line) {
    var message
    try { message = JSON.parse(line) } catch (e) { return }
    if (message.event === "ready") {
      lspReady = true; lspStatus = ""
      bridgeProc.write(JSON.stringify({cmd: "open", text: editor.text}) + "\n")
    } else if (message.event === "completions" && message.seq === completionSeq) {
      completions = Array.isArray(message.items) ? message.items.slice(0, 6) : []
      selectedCompletion = 0
    } else if (message.event === "error" || message.event === "stopped") {
      lspReady = false; lspStatus = "Rust suggestions unavailable"
    }
  }
  function requestCompletion() {
    if (!lspReady || !bridgeProc.running) return
    var before = editor.text.slice(0, editor.cursorPosition).split("\n")
    completionSeq++
    bridgeProc.write(JSON.stringify({cmd: "update", text: editor.text,
      line: before.length - 1, character: before[before.length - 1].length, seq: completionSeq}) + "\n")
  }
  function applyCompletion(item) {
    if (!item || typeof item.insert !== "string") return
    var pos = editor.cursorPosition
    var match = editor.text.slice(0, pos).match(/[A-Za-z_][A-Za-z0-9_]*$/)
    var start = pos - (match ? match[0].length : 0)
    editor.text = editor.text.slice(0, start) + item.insert + editor.text.slice(pos)
    editor.cursorPosition = start + item.insert.length
    completions = []
    editor.forceActiveFocus()
  }
  function changeIndent(dedent) {
    var pos = editor.cursorPosition
    if (!dedent) { editor.insert(pos, "    "); editor.cursorPosition = pos + 4; return }
    var start = editor.text.lastIndexOf("\n", pos - 1) + 1
    var spaces = /^ {1,4}/.exec(editor.text.slice(start, start + 4))
    if (spaces) { editor.remove(start, start + spaces[0].length); editor.cursorPosition = Math.max(start, pos - spaces[0].length) }
  }
  Process { id: ensureProc; onExited: function(code) { if (code === 0) { statusFile.reload(); root.refreshIfReady() } else root.runStatus = "Could not prepare the Rustlings workspace." } }
  Process {
    id: updateProc
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.runStatus = String(text || "").trim() }
    onExited: statusFile.reload()
  }
  Process {
    id: testProc
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.runOutput = String(text || "").slice(-20000) }
    onExited: function(code) {
      statusFile.reload()
      root.runStatus = code === 0 ? "Completed!" : "Rustlings check did not pass"
      Qt.callLater(function() { if (root.editorOpen && root.opened) editor.forceActiveFocus() })
    }
  }
  Process { id: launchProc; onExited: function(code) { if (code !== 0) root.runStatus = "Could not open VS Code." } }
  Process {
    id: bridgeProc
    stdinEnabled: true
    stdout: SplitParser { onRead: function(line) { root.handleLspLine(line) } }
    onExited: { root.lspReady = false; if (root.editorOpen) root.lspStatus = "Rust suggestions unavailable" }
  }
  Timer { id: codeHighlightTimer; interval: 80; onTriggered: { root.highlightedHtml = RustSyntax.toHtml(editor.text, root.syntaxColors); root.lineNumberText = RustSyntax.lineNumbers(editor.text) } }
  Timer { id: completionTimer; interval: 280; onTriggered: root.requestCompletion() }
  Timer { id: autosave; interval: 600; onTriggered: root.saveEditor() }
  Timer { id: autosaveDeadline; interval: 3000; onTriggered: root.saveEditor() }
  Component.onDestruction: if (editorOpen) saveEditor()

  KeyboardPanel {
    id: popup
    anchorItem: root.anchorItem
    owner: root.barIdentity
    bar: root.bar
    open: root.opened
    centerOnBar: false
    contentWidth: popup.fittedContentWidth(Style.space(root.editorOpen ? 760 : 600))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)
    Item {
      anchors.fill: parent
      implicitHeight: column.implicitHeight
      focus: true
      Keys.onEscapePressed: root.close()
      Column {
        id: column
        width: parent.width
        spacing: Style.space(10)
        Text { text: "Rustlings · official learning path"; color: Commons.Color.accent; font.family: Style.font.family; font.pixelSize: Style.font.title }
        Text { text: root.completed.length + " / " + root.exercises.length + " completed · upstream " + (root.catalog.revision || "bundled").slice(0, 8); color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.body }
        Controls.ScrollView {
          visible: !root.editorOpen
          width: parent.width
          height: Style.space(180)
          clip: true
          Column {
            width: parent.width
            spacing: Style.space(2)
            Repeater {
              model: root.exercises
              Button {
                required property var modelData
                width: parent.width
                leftAlign: true
                selected: root.exercise && root.exercise.id === modelData.id
                text: (root.completed.indexOf(modelData.id) >= 0 ? "✓  " : "○  ") + modelData.id + " · " + modelData.topic
                onClicked: root.hostWidget.selectExercise(modelData.id)
              }
            }
          }
        }
        Text { visible: root.exercise !== null; text: root.exercise ? root.exercise.id + " · " + root.exercise.topic : "Preparing Rustlings…"; color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.title }
        Text { visible: root.exerciseComplete; text: "✓ Completed"; color: Commons.Color.accent; font.family: Style.font.family; font.pixelSize: Style.font.body }
        Button { visible: root.nextExercise !== null && root.exerciseComplete; text: "Next: " + (root.nextExercise ? root.nextExercise.id : ""); selected: true; onClicked: root.nextChallenge() }
        Controls.ScrollView {
          visible: root.exercise && root.exercise.instructions !== ""
          width: parent.width
          height: Style.space(root.editorOpen ? 75 : 130)
          clip: true
          Controls.TextArea { text: root.exercise ? RustSyntax.toProseHtml(root.exercise.instructions, root.syntaxColors) : ""; readOnly: true; textFormat: TextEdit.RichText; wrapMode: TextEdit.Wrap; color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.body }
        }
        Text { visible: root.hintShown && root.exercise; width: parent.width; textFormat: Text.RichText; text: root.exercise ? RustSyntax.toProseHtml(root.exercise.hint, root.syntaxColors) : ""; wrapMode: Text.WordWrap; color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.body }
        Row {
          spacing: Style.space(8)
          Button { text: root.hintShown ? "Hide hint" : "Show hint"; onClicked: root.hintShown = !root.hintShown }
          Button { text: root.solutionShown ? "Hide solution" : "Show solution"; onClicked: root.showSolution() }
          Button { visible: !root.editorOpen; text: "Solve here"; selected: true; onClicked: root.openEditor() }
          Button { visible: root.editorOpen; text: "Back"; onClicked: root.leaveEditor() }
          Button { visible: root.editorOpen; text: "Save"; onClicked: root.saveEditor() }
          Button { visible: root.editorOpen; text: "Run"; selected: true; enabled: !testProc.running; onClicked: root.runTests() }
          Button { text: "Open in VS Code"; onClicked: root.launch() }
        }
        Controls.ScrollView {
          visible: root.solutionShown
          width: parent.width
          height: Style.space(150)
          clip: true
          Controls.TextArea { text: root.solutionText; readOnly: true; textFormat: TextEdit.PlainText; wrapMode: TextEdit.NoWrap; color: Commons.Color.foreground; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: Style.font.body }
        }
        Column {
          visible: root.editorOpen
          width: parent.width
          spacing: Style.space(5)
          Controls.ScrollView {
            id: codeScroll
            width: parent.width
            height: Style.space(root.runOutput !== "" ? 270 : 340)
            clip: true
            background: Rectangle { color: Commons.Color.background; radius: Style.cornerRadius }
            Controls.TextArea {
              id: editor
              readOnly: testProc.running
              activeFocusOnTab: false
              Keys.priority: Keys.BeforeItem
              textFormat: TextEdit.PlainText
              wrapMode: TextEdit.NoWrap
              font.family: "JetBrainsMono Nerd Font"
              font.pixelSize: Style.font.body
              color: root.highlightedHtml === "" ? Commons.Color.foreground : "transparent"
              selectionColor: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.28)
              selectedTextColor: "transparent"
              cursorDelegate: Rectangle { width: Style.space(2); color: Commons.Color.accent }
              selectByMouse: true
              leftPadding: Style.space(48)
              rightPadding: Style.space(10)
              topPadding: Style.space(10)
              bottomPadding: Style.space(10)
              background: Rectangle {
                color: Commons.Color.background
                clip: true
                TextEdit {
                  x: -codeScroll.contentItem.contentX
                  y: -codeScroll.contentItem.contentY
                  width: parent.width
                  height: Math.max(parent.height, implicitHeight)
                  enabled: false; readOnly: true
                  textFormat: TextEdit.RichText; wrapMode: TextEdit.NoWrap
                  text: root.highlightedHtml
                  font.family: editor.font.family; font.pixelSize: editor.font.pixelSize
                  color: Commons.Color.foreground
                  leftPadding: editor.leftPadding; rightPadding: editor.rightPadding; topPadding: editor.topPadding
                }
                TextEdit {
                  y: -codeScroll.contentItem.contentY
                  width: Style.space(39)
                  height: Math.max(parent.height, implicitHeight)
                  enabled: false; readOnly: true
                  textFormat: TextEdit.PlainText; wrapMode: TextEdit.NoWrap
                  text: root.lineNumberText
                  font.family: editor.font.family; font.pixelSize: editor.font.pixelSize
                  color: Commons.Color.muted
                  horizontalAlignment: Text.AlignRight
                  rightPadding: Style.space(5); topPadding: editor.topPadding
                }
              }
              onTextChanged: { codeHighlightTimer.restart(); if (root.editorOpen && text !== root.savedText) { autosave.restart(); if (!autosaveDeadline.running) autosaveDeadline.start(); completionTimer.restart(); root.completions = [] } }
              onCursorPositionChanged: { root.completionSeq++; root.completions = [] }
              Keys.onPressed: function(event) {
                if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Space) { root.requestCompletion(); event.accepted = true }
                else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_S) { root.saveEditor(); event.accepted = true }
                else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Return) { root.runTests(); event.accepted = true }
              }
              Keys.onTabPressed: function(event) { root.changeIndent(!!(event.modifiers & Qt.ShiftModifier)); event.accepted = true }
              Keys.onBacktabPressed: function(event) { root.changeIndent(true); event.accepted = true }
            }
          }
          Text { text: root.lspStatus || "Ctrl+Space for Rust suggestions"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.body }
          Repeater {
            model: root.completions
            Button { required property var modelData; width: parent.width; leftAlign: true; text: modelData.label; onClicked: root.applyCompletion(modelData) }
          }
        }
        Controls.ScrollView {
          visible: root.runOutput !== ""
          width: parent.width
          height: Style.space(120)
          clip: true
          Controls.TextArea { text: root.runOutput; readOnly: true; activeFocusOnPress: false; textFormat: TextEdit.PlainText; wrapMode: TextEdit.Wrap; color: Commons.Color.foreground; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: Style.font.body }
        }
        Text { visible: root.runStatus !== ""; width: parent.width; text: root.runStatus; wrapMode: Text.WordWrap; color: Commons.Color.accent; font.family: Style.font.family; font.pixelSize: Style.font.body }
      }
    }
  }
}
