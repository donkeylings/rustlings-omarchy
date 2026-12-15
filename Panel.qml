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
  // A scroll area keeps the mouse wheel even when it has nothing to scroll.
  // Hand the wheel to the page instead, so the whole popup or window scrolls.
  component PageWheel: WheelHandler {
    required property Controls.ScrollView view
    required property Flickable page
    target: null
    enabled: page !== null && view.contentHeight <= view.height + 1
    onWheel: function(event) {
      var delta = event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.angleDelta.y * 0.6
      page.contentY = Math.max(0, Math.min(page.contentHeight - page.height, page.contentY - delta))
    }
  }
  id: root
  moduleName: "community.rustling"
  manageIpc: false
  property var anchorItem: null
  property var hostWidget: null
  readonly property var barIdentity: hostWidget || root
  property var catalog: ({exercises: [], completed: [], conflicts: []})
  property bool editorOpen: false
  property bool detached: false
  property bool openingEditor: false
  property bool skipInitialCheck: false
  property bool hintShown: false
  property bool testsShown: false
  property bool compareShown: false
  property string comparePendingId: ""
  property string upstreamText: ""
  property bool solutionShown: false
  property bool solutionConfirmShown: false
  property bool resetConfirmShown: false
  property var resetPreview: null
  property string solutionText: ""
  property string hiddenTests: ""
  readonly property string taskNotes: EditorSource.taskNotes(editor.text, exercise ? exercise.instructions : "")
  readonly property Flickable pageView: detached ? windowScroll : popupScroll
  property string savedText: ""
  property string highlightedHtml: ""
  property string lineNumberText: ""
  property string runOutput: ""
  property var diagnostics: []
  property bool outputExpanded: false
  property string runStatus: ""
  property bool saveConfirmed: false
  property string saveError: ""
  property bool pendingRefresh: false
  property bool pathScrollPending: false
  property string pendingEditorId: ""
  readonly property bool lightCodeTheme: Commons.Color.background.hslLightness > 0.5
  readonly property var syntaxColors: ({
    keyword: lightCodeTheme ? "#5b21b6" : "#c4b5fd",
    type: lightCodeTheme ? "#1d4ed8" : "#93c5fd",
    string: lightCodeTheme ? "#166534" : "#86efac",
    number: lightCodeTheme ? "#9a3412" : "#fdba74",
    comment: lightCodeTheme ? "#596170" : "#9ca3af",
    macro: lightCodeTheme ? "#92400e" : "#fbbf24"
  })
  readonly property string highlightedTests: RustSyntax.toHtml(hiddenTests, syntaxColors)
  readonly property string highlightedUpstream: RustSyntax.toHtml(upstreamText, syntaxColors)
  readonly property string dataPath: Quickshell.env("HOME") + "/.local/share/rustling"
  readonly property string workPath: dataPath + "/rustlings"
  readonly property string wrapperPath: Qt.resolvedUrl("rustlings_wrapper.py").toString().replace(/^file:\/\//, "")
  readonly property string upstreamPath: wrapperPath.replace(/rustlings_wrapper\.py$/, "upstream")
  readonly property var exercises: catalog.exercises || []
  readonly property var completed: catalog.completed || []
  readonly property string selectedId: hostWidget ? hostWidget.exerciseId : ""
  readonly property var exercise: {
    for (var i = 0; i < exercises.length; i++) if (exercises[i].id === selectedId) return exercises[i]
    for (var j = 0; j < exercises.length; j++) if (completed.indexOf(exercises[j].id) < 0) return exercises[j]
    return exercises.length ? exercises[0] : null
  }
  readonly property bool exerciseComplete: exercise && completed.indexOf(exercise.id) >= 0
  readonly property bool exerciseConflict: exercise && (catalog.conflicts || []).indexOf(exercise.path) >= 0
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
      try {
        root.catalog = JSON.parse(text())
        if (root.pathScrollPending) Qt.callLater(root.scrollToCurrentExercise)
      }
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
      var parts = EditorSource.splitRustlings(text(), root.exercise.hideTests)
      root.savedText = parts.source
      root.hiddenTests = parts.hiddenTests
      root.testsShown = false
      editor.text = parts.source
      editor.cursorPosition = 0
      root.editorOpen = true
      root.openingEditor = false
      var checkAfterLoad = !root.skipInitialCheck
      root.skipInitialCheck = false
      var loadedId = root.exercise.id
      Qt.callLater(function() {
        if (!root.editorOpen || !root.exercise || root.exercise.id !== loadedId) return
        editor.forceActiveFocus()
        if (checkAfterLoad) root.runTests()
      })
    }
    onLoadFailed: if (root.openingEditor) { root.openingEditor = false; root.skipInitialCheck = false; root.runStatus = "Could not open the exercise file." }
  }
  FileView {
    id: solutionFile
    path: root.exercise ? root.workPath + "/" + root.exercise.solution : ""
    watchChanges: false
    printErrors: false
    onLoaded: root.solutionText = text()
    onLoadFailed: root.solutionText = "Reference solution unavailable."
  }
  FileView {
    id: upstreamFile
    path: root.exercise ? root.upstreamPath + "/" + root.exercise.path : ""
    watchChanges: false
    printErrors: false
    onLoaded: {
      if (!root.exercise || root.comparePendingId !== root.exercise.id) return
      root.upstreamText = EditorSource.splitRustlings(text(), root.exercise.hideTests).source
      root.comparePendingId = ""
      root.compareShown = true
    }
    onLoadFailed: {
      if (root.comparePendingId === "") return
      root.comparePendingId = ""
      root.runStatus = "Could not open the newer upstream exercise. Try checking for updates again."
    }
  }

  Component.onCompleted: { ensureProc.command = ["python3", wrapperPath, "ensure"]; ensureProc.running = true }
  onSyntaxColorsChanged: codeHighlightTimer.restart()
  property string shownExerciseId: ""
  onExerciseChanged: {
    // Reloading the catalog after every check rebuilds the exercise object;
    // only reset the view when a different exercise is selected.
    var id = exercise ? exercise.id : ""
    if (id === shownExerciseId) return
    shownExerciseId = id
    hintShown = false; testsShown = false; compareShown = false; comparePendingId = ""; upstreamText = ""; solutionShown = false; solutionConfirmShown = false; resetConfirmShown = false; resetPreview = null; solutionText = ""; diagnostics = []
    if (pendingEditorId !== "") Qt.callLater(root.openPendingEditor)
  }
  onOpenedChanged: if (opened) schedulePathScroll()
  onEditorOpenChanged: if (!editorOpen && opened) schedulePathScroll()

  IpcHandler {
    target: "community.rustling.editor"
    function show(): void { root.open(); root.openEditor() }
    function hide(): void { root.leaveEditor(); root.close() }
    function runTests(): void { root.runTests() }
  }
  function open() {
    if (detached) return
    controller.show()
    schedulePathScroll()
    pendingRefresh = true
    refreshIfReady()
  }
  function schedulePathScroll() {
    pathScrollPending = true
    Qt.callLater(root.scrollToCurrentExercise)
  }
  function scrollToCurrentExercise() {
    if (!pathScrollPending || !exercise || !pathList.visible || !pathList.contentItem) return
    var index = exercises.findIndex(function(item) { return item.id === exercise.id })
    var row = pathRepeater.itemAt(index)
    if (!row) return
    var flickable = pathList.contentItem
    var maxY = Math.max(0, flickable.contentHeight - pathList.height)
    flickable.contentY = Math.max(0, Math.min(maxY, row.y + row.height / 2 - pathList.height / 2))
    pathScrollPending = false
  }
  function refreshIfReady() {
    if (!pendingRefresh || ensureProc.running || updateProc.running || editorOpen || openingEditor) return
    pendingRefresh = false
    runStatus = "Preparing Rustlings exercises…"
    updateProc.command = ["python3", wrapperPath, "refresh"]
    updateProc.running = true
  }
  function close() {
    if (detached) {
      if (saveEditor()) detached = false
      return
    }
    if (leaveEditor()) controller.hide()
  }
  function toggle() { opened || detached ? close() : open() }
  function openWindow() {
    if (detached || !saveEditor()) return
    controller.hide()
    detached = true
    schedulePathScroll()
    Qt.callLater(function() { if (root.editorOpen && !root.testsShown) editor.forceActiveFocus() })
  }
  function returnToPopup() {
    if (!saveEditor()) return
    detached = false
    open()
  }
  function selectExercise(id) {
    if (testProc.running || resetProc.running || previewProc.running || ensureProc.running || updateProc.running || openingEditor || resetConfirmShown) return false
    if (editorOpen && !leaveEditor()) return false
    runOutput = ""; diagnostics = []; runStatus = ""; outputExpanded = false
    return true
  }
  function nextChallenge() {
    if (!nextExercise || !hostWidget) return
    pendingEditorId = nextExercise.id
    if (!hostWidget.selectExercise(pendingEditorId)) { pendingEditorId = ""; return }
    Qt.callLater(root.openPendingEditor)
  }
  function openPendingEditor() {
    if (!exercise || exercise.id !== pendingEditorId) return
    pendingEditorId = ""
    openEditor()
  }
  function openEditor() {
    if (!exercise || openingEditor || editorOpen || updateProc.running || ensureProc.running) return
    // Keep the implicit first-unfinished selection stable when progress updates.
    if (hostWidget && selectedId !== exercise.id && !hostWidget.selectExercise(exercise.id)) return
    testsShown = false
    openingEditor = true
    sourceFile.reload()
  }
  function leaveEditor() {
    if (!editorOpen) return true
    if (!saveEditor()) return false
    editorOpen = false
    testsShown = false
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
    if (!exercise || !editorOpen || testProc.running || resetProc.running || resetConfirmShown || !saveEditor()) return
    runOutput = ""; diagnostics = []; runStatus = "Running Rustlings check…"
    testProc.command = ["python3", wrapperPath, "run", exercise.id]
    testProc.running = true
  }
  function showSolution() {
    if (solutionShown) { solutionShown = false; return }
    solutionConfirmShown = true
  }
  function confirmSolution() {
    solutionConfirmShown = false
    solutionShown = true
    solutionFile.reload()
  }
  function toggleUpstreamCompare() {
    if (compareShown) { compareShown = false; return }
    if (!exercise || !exerciseConflict || !editorOpen || !saveEditor()) return
    comparePendingId = exercise.id
    upstreamFile.reload()
  }
  function previewReset() {
    if (!exercise || previewProc.running || resetProc.running || testProc.running || !saveEditor()) return
    resetPreview = null
    runStatus = "Preparing reset preview…"
    previewProc.command = ["python3", wrapperPath, "reset-preview", exercise.id]
    previewProc.running = true
  }
  function confirmReset() {
    if (!resetPreview || !exercise || resetProc.running) return
    resetConfirmShown = false
    runStatus = "Resetting exercise…"
    resetProc.command = ["python3", wrapperPath, "reset", exercise.id, resetPreview.current_hash, resetPreview.original_hash]
    resetProc.running = true
  }
  function applyEdit(change) {
    if (change.end > change.start) editor.remove(change.start, change.end)
    editor.insert(change.start, change.text)
    editor.select(change.selectionStart, change.selectionEnd)
  }
  function changeIndent(dedent) {
    // insert() and remove() ignore readOnly, so check it while Rustlings runs.
    if (!editor.readOnly) applyEdit(EditorSource.indent(editor.text, editor.selectionStart, editor.selectionEnd, dedent))
  }
  function showDiagnostic(item) {
    if (item.line > EditorSource.lineCount(editor.text)) { testsShown = hiddenTests !== ""; return }
    testsShown = false
    editor.forceActiveFocus()
    editor.cursorPosition = EditorSource.offsetOf(editor.text, item.line, item.column)
  }
  Process { id: ensureProc; onExited: function(code) { if (code === 0) { statusFile.reload(); root.refreshIfReady() } else root.runStatus = "Could not prepare the Rustlings workspace." } }
  Process {
    id: updateProc
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.runStatus = String(text || "").trim() }
    onExited: statusFile.reload()
  }
  Process {
    id: testProc
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: {
        root.runOutput = String(text || "").slice(-20000)
        root.diagnostics = root.exercise ? EditorSource.diagnostics(root.runOutput, root.exercise.path) : []
      }
    }
    onExited: function(code) {
      statusFile.reload()
      root.runStatus = code === 0 ? "Completed!" : "Rustlings check did not pass"
      Qt.callLater(function() { if (root.editorOpen && root.opened && !root.testsShown) editor.forceActiveFocus() })
    }
  }
  Process {
    id: previewProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          root.resetPreview = JSON.parse(String(text || ""))
          root.resetConfirmShown = true
          root.runStatus = ""
        } catch (e) { root.runStatus = "Could not preview the starter file. Check your network connection and try again." }
      }
    }
    onExited: function(code) { if (code !== 0) { root.resetConfirmShown = false; root.runStatus = "Could not preview the starter file. Check your network connection and try again." } }
  }
  Process {
    id: resetProc
    onExited: function(code) {
      if (code !== 0) { root.runStatus = "Reset failed. Preview the exercise again."; return }
      root.resetPreview = null
      root.runOutput = ""
      root.diagnostics = []
      root.runStatus = "Exercise reset. Previous work was backed up."
      statusFile.reload()
      root.skipInitialCheck = true
      root.openingEditor = true
      sourceFile.reload()
    }
  }
  Timer { id: codeHighlightTimer; interval: 80; onTriggered: { root.highlightedHtml = RustSyntax.toHtml(editor.text, root.syntaxColors); root.lineNumberText = RustSyntax.lineNumbers(editor.text) } }
  Timer { id: autosave; interval: 600; onTriggered: root.saveEditor() }
  Timer { id: autosaveDeadline; interval: 3000; onTriggered: root.saveEditor() }
  Component.onDestruction: if (editorOpen) saveEditor()

  FloatingWindow {
    id: detachedWindow
    visible: root.detached
    title: "Rustling · " + (root.exercise ? root.exercise.id : "learning path")
    color: Commons.Color.background
    implicitWidth: 1100
    implicitHeight: 850
    minimumSize: Qt.size(480, 400)
    screen: root.anchorItem && root.anchorItem.QsWindow.window ? root.anchorItem.QsWindow.window.screen : null
    onVisibleChanged: {
      if (!visible && root.detached) {
        root.saveEditor()
        root.detached = false
      }
    }

    Item {
      anchors.fill: parent
      focus: true
      Keys.onEscapePressed: root.close()
      Flickable {
        id: windowScroll
        anchors.fill: parent
        anchors.margins: Style.space(18)
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar { policy: windowScroll.contentHeight > windowScroll.height ? Controls.ScrollBar.AlwaysOn : Controls.ScrollBar.AlwaysOff }
      }
    }
  }

  KeyboardPanel {
    id: popup
    anchorItem: root.anchorItem
    owner: root.barIdentity
    bar: root.bar
    open: root.opened && !root.detached
    centerOnBar: false
    contentWidth: popup.fittedContentWidth(Style.space(root.editorOpen ? 760 : 600))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)
    Item {
      id: popupContent
      anchors.fill: parent
      implicitHeight: column.implicitHeight
      focus: true
      Keys.onEscapePressed: root.close()
      // The popup is capped to the screen height; scroll when the content is taller.
      Flickable {
        id: popupScroll
        anchors.fill: parent
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height
        Controls.ScrollBar.vertical: Controls.ScrollBar { policy: popupScroll.contentHeight > popupScroll.height ? Controls.ScrollBar.AlwaysOn : Controls.ScrollBar.AlwaysOff }
      }
      Column {
        id: column
        parent: root.detached ? windowScroll.contentItem : popupScroll.contentItem
        width: parent.width
        spacing: Style.space(10)
        Text { text: "Rustlings · official learning path"; color: Commons.Color.accent; font.family: Style.font.family; font.pixelSize: Style.font.title }
        Text { text: root.completed.length + " / " + root.exercises.length + " completed · upstream " + (root.catalog.revision || "bundled").slice(0, 8); color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.body }
        Controls.ScrollView {
          id: pathList
          PageWheel { view: pathList; page: root.pageView }
          visible: !root.editorOpen
          width: parent.width
          height: Style.space(root.detached ? 360 : 180)
          clip: true
          Column {
            width: parent.width
            spacing: Style.space(2)
            Repeater {
              id: pathRepeater
              model: root.exercises
              onCountChanged: if (root.pathScrollPending) Qt.callLater(root.scrollToCurrentExercise)
              Button {
                required property var modelData
                width: parent.width
                leftAlign: true
                selected: root.exercise && root.exercise.id === modelData.id
                text: (root.completed.indexOf(modelData.id) >= 0 ? "✓  " : "○  ") + modelData.id + " · " + modelData.topic + (root.catalog.conflicts && root.catalog.conflicts.indexOf(modelData.path) >= 0 ? " · upstream changed" : "")
                onClicked: root.hostWidget.selectExercise(modelData.id)
              }
            }
          }
        }
        Text { visible: root.exercise !== null; text: root.exercise ? root.exercise.id + " · " + root.exercise.topic : "Preparing Rustlings…"; color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.title }
        Text { visible: root.exerciseConflict; width: parent.width; text: "Upstream changed this exercise. Your edits were kept; open Solve to compare versions."; textFormat: Text.PlainText; wrapMode: Text.WordWrap; color: Commons.Color.accent; font.family: Style.font.family; font.pixelSize: Style.font.body }
        Text { visible: root.exerciseComplete; text: "✓ Completed"; color: root.lightCodeTheme ? "#166534" : "#86efac"; font.family: Style.font.family; font.pixelSize: Style.font.body }
        Button {
          visible: root.nextExercise !== null && root.exerciseComplete
          text: "Next exercise: " + (root.nextExercise ? root.nextExercise.id : "") + " →"
          selected: true
          foreground: root.lightCodeTheme ? "#166534" : "#86efac"
          accent: "#22c55e"
          onClicked: root.nextChallenge()
        }
        Controls.ScrollView {
          id: scrollArea1
          PageWheel { view: scrollArea1; page: root.pageView }
          visible: root.editorOpen && root.exercise && root.exercise.instructions !== ""
          width: parent.width
          height: Math.min(Style.space(root.detached ? 180 : 75),
                           Math.max(Style.space(28), instructionsText.contentHeight + instructionsText.topPadding + instructionsText.bottomPadding))
          clip: true
          Controls.TextArea {
            id: instructionsText
            text: root.exercise ? RustSyntax.toProseHtml(root.exercise.instructions, root.syntaxColors) : ""
            readOnly: true
            textFormat: TextEdit.RichText
            onLinkActivated: function(link) { Qt.openUrlExternally(link) }
            wrapMode: TextEdit.Wrap
            color: Commons.Color.foreground
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }
        }
        Column {
          visible: root.detached && root.editorOpen && root.taskNotes !== ""
          width: parent.width
          spacing: Style.space(4)
          Text { text: "Task notes"; color: Commons.Color.accent; font.family: Style.font.family; font.pixelSize: Style.font.body }
          Text { width: parent.width; text: root.taskNotes; textFormat: Text.PlainText; wrapMode: Text.WordWrap; color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.body }
        }
        Text {
          visible: root.hintShown && root.exercise
          width: parent.width
          textFormat: Text.RichText
          text: root.exercise ? RustSyntax.toProseHtml(root.exercise.hint, root.syntaxColors) : ""
          onLinkActivated: function(link) { Qt.openUrlExternally(link) }
          linkColor: Commons.Color.accent
          wrapMode: Text.WordWrap
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }
        Row {
          spacing: Style.space(8)
          Button { text: root.hintShown ? "Hide hint" : "Show hint"; onClicked: root.hintShown = !root.hintShown }
          Button { visible: !root.editorOpen; text: "Solve"; selected: true; onClicked: root.openEditor() }
          Button { visible: root.editorOpen; text: "Back"; onClicked: root.leaveEditor() }
          Button { visible: root.editorOpen; text: "Save"; onClicked: root.saveEditor() }
          Button { visible: root.editorOpen; text: "Run"; selected: true; enabled: !testProc.running; onClicked: root.runTests() }
          Button { visible: root.editorOpen && root.hiddenTests !== ""; text: root.testsShown ? "Back to code" : "View tests"; onClicked: { root.testsShown = !root.testsShown; if (!root.testsShown) editor.forceActiveFocus() } }
          Button { visible: root.editorOpen && root.exerciseConflict; text: root.compareShown ? "Hide upstream" : "Compare upstream"; onClicked: root.toggleUpstreamCompare() }
          Button { text: "Reset…"; enabled: !previewProc.running && !resetProc.running && !testProc.running; onClicked: root.previewReset() }
          Button { text: root.detached ? "Use popup" : "Open window"; onClicked: root.detached ? root.returnToPopup() : root.openWindow() }
        }
        Button {
          text: root.solutionShown ? "Hide reference solution" : "Reveal reference solution…"
          foreground: Commons.Color.muted
          onClicked: root.showSolution()
        }
        Column {
          visible: root.solutionConfirmShown
          width: parent.width
          spacing: Style.space(6)
          Text { width: parent.width; text: "Reveal the reference solution? Try the hint and compiler feedback first—the point is to learn by working through the exercise."; textFormat: Text.PlainText; wrapMode: Text.WordWrap; color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.body }
          Row {
            spacing: Style.space(8)
            Button { text: "No, keep trying"; selected: true; onClicked: root.solutionConfirmShown = false }
            Button { text: "Yes, show solution"; onClicked: root.confirmSolution() }
          }
        }
        Column {
          visible: root.resetConfirmShown && root.resetPreview !== null
          width: parent.width
          spacing: Style.space(6)
          Text { width: parent.width; text: root.resetPreview ? "Reset " + root.resetPreview.path + "? This replaces your current code and marks the exercise pending. A backup of your code will be saved." : ""; textFormat: Text.PlainText; wrapMode: Text.WordWrap; color: Commons.Color.foreground; font.family: Style.font.family; font.pixelSize: Style.font.body }
          Text { text: "Your current file"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.body }
          Controls.ScrollView {
            id: scrollArea2
            PageWheel { view: scrollArea2; page: root.pageView }
            width: parent.width; height: Style.space(100); clip: true
            Controls.TextArea { text: root.resetPreview && root.exercise ? EditorSource.splitRustlings(root.resetPreview.current, root.exercise.hideTests).source : ""; readOnly: true; textFormat: TextEdit.PlainText; wrapMode: TextEdit.NoWrap; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: Style.font.body }
          }
          Text { text: "Starter file to restore"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.body }
          Controls.ScrollView {
            id: scrollArea3
            PageWheel { view: scrollArea3; page: root.pageView }
            width: parent.width; height: Style.space(100); clip: true
            Controls.TextArea { text: root.resetPreview && root.exercise ? EditorSource.splitRustlings(root.resetPreview.original, root.exercise.hideTests).source : ""; readOnly: true; textFormat: TextEdit.PlainText; wrapMode: TextEdit.NoWrap; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: Style.font.body }
          }
          Row {
            spacing: Style.space(8)
            Button { text: "Cancel"; selected: true; onClicked: root.resetConfirmShown = false }
            Button { text: "Reset exercise"; onClicked: root.confirmReset() }
          }
        }
        Controls.ScrollView {
          id: scrollArea4
          PageWheel { view: scrollArea4; page: root.pageView }
          visible: root.solutionShown
          width: parent.width
          height: Style.space(root.detached ? 260 : 150)
          clip: true
          Controls.TextArea { text: root.solutionText; readOnly: true; textFormat: TextEdit.PlainText; wrapMode: TextEdit.NoWrap; color: Commons.Color.foreground; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: Style.font.body }
        }
        Column {
          visible: root.editorOpen && !root.resetConfirmShown
          width: parent.width
          spacing: Style.space(5)
          Controls.ScrollView {
            id: codeScroll
            PageWheel { view: codeScroll; page: root.pageView }
            visible: !root.testsShown
            width: parent.width
            // Fit the code, between a small minimum and a cap; the page scrolls for the rest.
            height: Math.max(Style.space(120), Math.min(editor.implicitHeight,
                    root.detached ? Math.round(detachedWindow.height * 0.65) : Style.space(340)))
            clip: true
            background: Rectangle { color: Commons.Color.background; radius: Style.cornerRadius }
            Controls.TextArea {
              id: editor
              readOnly: testProc.running || resetProc.running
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
                Repeater {
                  model: root.diagnostics
                  Rectangle {
                    required property var modelData
                    readonly property color tint: modelData.severity === "error" ? "#ef4444" : "#f59e0b"
                    visible: modelData.line <= EditorSource.lineCount(editor.text)
                    y: editor.positionToRectangle(EditorSource.offsetOf(editor.text, modelData.line, 1)).y - codeScroll.contentItem.contentY
                    width: parent.width
                    height: editor.cursorRectangle.height
                    color: Qt.rgba(tint.r, tint.g, tint.b, 0.18)
                    Rectangle { width: Style.space(3); height: parent.height; color: parent.tint }
                  }
                }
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
              onTextChanged: { root.diagnostics = []; codeHighlightTimer.restart(); if (root.editorOpen && text !== root.savedText) { autosave.restart(); if (!autosaveDeadline.running) autosaveDeadline.start() } }
              Keys.onPressed: function(event) {
                if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_S) { root.saveEditor(); event.accepted = true }
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                  if (event.modifiers & Qt.ControlModifier) root.runTests()
                  else if (!readOnly) root.applyEdit(EditorSource.newline(text, selectionStart, selectionEnd))
                  event.accepted = true
                }
                else if (event.text === "}" && !readOnly && selectionStart === selectionEnd) {
                  root.applyEdit(EditorSource.closingBrace(text, cursorPosition)); event.accepted = true
                }
              }
              Keys.onTabPressed: function(event) { root.changeIndent(!!(event.modifiers & Qt.ShiftModifier)); event.accepted = true }
              Keys.onBacktabPressed: function(event) { root.changeIndent(true); event.accepted = true }
            }
          }
          Controls.ScrollView {
            id: scrollArea5
            PageWheel { view: scrollArea5; page: root.pageView }
            visible: root.testsShown && root.hiddenTests !== ""
            width: parent.width
            height: codeScroll.height
            clip: true
            background: Rectangle { color: Commons.Color.background; radius: Style.cornerRadius }
            Controls.TextArea {
              text: root.highlightedTests !== "" ? root.highlightedTests : root.hiddenTests
              readOnly: true
              selectByMouse: true
              textFormat: root.highlightedTests !== "" ? TextEdit.RichText : TextEdit.PlainText
              wrapMode: TextEdit.NoWrap
              color: Commons.Color.foreground
              font.family: "JetBrainsMono Nerd Font"
              font.pixelSize: Style.font.body
            }
          }
        }
        Column {
          visible: root.editorOpen && !root.resetConfirmShown && root.diagnostics.length > 0
          width: parent.width
          spacing: Style.space(3)
          Repeater {
            model: root.diagnostics.slice(0, 4)
            Text {
              required property var modelData
              width: parent.width
              text: (modelData.line > EditorSource.lineCount(editor.text) ? "Tests, line " : "Line ") + modelData.line + " · " + modelData.severity + ": " + modelData.message
              textFormat: Text.PlainText
              wrapMode: Text.WordWrap
              color: modelData.severity === "error" ? (root.lightCodeTheme ? "#b91c1c" : "#fca5a5") : (root.lightCodeTheme ? "#92400e" : "#fbbf24")
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.showDiagnostic(parent.modelData) }
            }
          }
          Text { visible: root.diagnostics.length > 4; text: "+" + (root.diagnostics.length - 4) + " more in compiler output"; color: Commons.Color.muted; font.family: Style.font.family; font.pixelSize: Style.font.body }
        }
        Text { visible: root.editorOpen && root.compareShown && root.exerciseConflict; text: "New upstream version (read-only)"; color: Commons.Color.accent; font.family: Style.font.family; font.pixelSize: Style.font.body }
        Controls.ScrollView {
          id: scrollArea6
          PageWheel { view: scrollArea6; page: root.pageView }
          visible: root.editorOpen && root.compareShown && root.exerciseConflict
          width: parent.width
          height: Style.space(root.detached ? 260 : 150)
          clip: true
          Controls.TextArea {
            text: root.highlightedUpstream
            readOnly: true
            selectByMouse: true
            textFormat: TextEdit.RichText
            wrapMode: TextEdit.NoWrap
            color: Commons.Color.foreground
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: Style.font.body
          }
        }
        Button {
          visible: root.runOutput !== ""
          text: root.outputExpanded ? "▲ Collapse compiler output" : "▼ Expand compiler output"
          foreground: Commons.Color.muted
          onClicked: root.outputExpanded = !root.outputExpanded
        }
        Controls.ScrollView {
          id: scrollArea7
          PageWheel { view: scrollArea7; page: root.pageView }
          visible: root.runOutput !== ""
          width: parent.width
          height: Style.space(root.detached ? (root.outputExpanded ? 420 : 220) : (root.outputExpanded ? 280 : 120))
          clip: true
          Controls.TextArea { text: root.runOutput; readOnly: true; activeFocusOnPress: false; textFormat: TextEdit.PlainText; wrapMode: TextEdit.Wrap; color: Commons.Color.foreground; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: Style.font.body }
        }
        Text { visible: root.runStatus !== ""; width: parent.width; text: root.runStatus; wrapMode: Text.WordWrap; color: Commons.Color.accent; font.family: Style.font.family; font.pixelSize: Style.font.body }
      }
    }
  }
}
