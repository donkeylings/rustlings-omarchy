import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Puzzles.js" as Puzzles
import "EditorSource.js" as EditorSource
import "RustSyntax.js" as RustSyntax
import "Progress.js" as Progress
import "Drafts.js" as Drafts

Panel {
  id: root
  moduleName: "community.rustling"
  manageIpc: false
  property var anchorItem: null
  property var hostWidget: null
  readonly property var barIdentity: hostWidget || root
  property date today: new Date()
  property bool hintShown: false
  property bool editorOpen: false
  property bool openingEditor: false
  property string savedText: ""
  property string hiddenTests: ""
  property string highlightedHtml: ""
  property string lineNumberText: ""
  readonly property bool lightCodeTheme: Commons.Color.background.hslLightness > 0.5
  readonly property var syntaxColors: ({
    keyword: lightCodeTheme ? "#5b21b6" : "#c4b5fd",
    type: lightCodeTheme ? "#1d4ed8" : "#93c5fd",
    string: lightCodeTheme ? "#166534" : "#86efac",
    number: lightCodeTheme ? "#9a3412" : "#fdba74",
    comment: lightCodeTheme ? "#596170" : "#9ca3af",
    macro: lightCodeTheme ? "#92400e" : "#fbbf24",
  })
  property string runOutput: ""
  property string runStatus: ""
  property var progress: ({completed: {}})
  property string runningPuzzleId: ""
  property string runningProjectKey: ""
  property string saveError: ""
  property bool saveConfirmed: false
  property bool draftKept: false
  property bool draftSaveConfirmed: false
  property string draftLoadState: ""
  property string draftConflict: ""
  property bool lspReady: false
  property bool restartLsp: false
  property string lspStatus: ""
  property string pluginVersion: ""
  property var completions: []
  property bool completionKeyboardMode: false
  property int selectedCompletion: 0
  property int completionSeq: 0
  property int diagnosticErrors: 0
  readonly property string level: hostWidget ? hostWidget.level : "beginner"
  readonly property string mode: hostWidget ? hostWidget.mode : "daily"
  readonly property var levelPuzzles: Puzzles.puzzles[level] || Puzzles.puzzles.beginner
  readonly property var puzzle: mode === "daily" ? Puzzles.puzzleFor(today, level)
    : Progress.selected(levelPuzzles, hostWidget ? hostWidget.puzzleId : "", progress)
  readonly property bool puzzleComplete: Progress.completed(progress, puzzle.id)
  readonly property var nextPuzzle: Progress.next(levelPuzzles, puzzle.id, progress)
  readonly property int completedCount: Progress.count(progress, levelPuzzles)
  readonly property string dayKey: Puzzles.dateKey(today)
  readonly property string projectKey: Progress.projectKey(mode, dayKey, level, puzzle, progress)
  readonly property string projectPuzzleId: projectKey.indexOf("puzzles/") === 0 ? puzzle.id : ""
  readonly property string projectDay: projectPuzzleId === "" ? projectKey.slice(0, 10) : dayKey
  readonly property string projectPath: Quickshell.env("HOME") + "/Documents/Daily Rust/" + projectKey
  readonly property string helperPath: Qt.resolvedUrl("open-challenge.sh").toString().replace(/^file:\/\//, "")
  readonly property string testsPath: Qt.resolvedUrl("run-tests.sh").toString().replace(/^file:\/\//, "")
  readonly property string bridgePath: Qt.resolvedUrl("lsp_bridge.py").toString().replace(/^file:\/\//, "")
  readonly property string progressPath: Qt.resolvedUrl("progress.py").toString().replace(/^file:\/\//, "")

  FileView {
    id: progressFile
    path: Quickshell.env("HOME") + "/.local/share/rustling/progress.json"
    watchChanges: true
    printErrors: false
    onLoaded: {
      try {
        var value = JSON.parse(text())
        root.progress = value && typeof value.completed === "object" && value.completed
          ? value : {completed: {}}
      } catch (e) { root.runStatus = "Could not read saved puzzle progress." }
    }
  }

  // Cursor positions and unsaved text that could not be written to the puzzle
  // file. Read before every write so several panels do not drop each other's
  // entries, and never overwritten when it cannot be parsed.
  FileView {
    id: draftFile
    path: Quickshell.env("HOME") + "/.local/share/rustling/drafts.json"
    watchChanges: false
    printErrors: false
    blockLoading: true
    atomicWrites: true
    blockWrites: true
    onLoaded: root.draftLoadState = "loaded"
    onLoadFailed: function(error) {
      root.draftLoadState = error === FileViewError.FileNotFound ? "missing" : "failed"
    }
    onSaved: root.draftSaveConfirmed = true
    onSaveFailed: root.draftSaveConfirmed = false
  }

  FileView {
    id: strings
    path: Qt.resolvedUrl("i18n/en.json").toString().replace(/^file:\/\//, "")
    blockLoading: true
    property var dict: ({})
    onLoaded: { try { dict = JSON.parse(text()) } catch (e) { dict = {} } }
    function t(key) { return dict[key] || key }
  }

  FileView {
    path: Qt.resolvedUrl("manifest.json").toString().replace(/^file:\/\//, "")
    blockLoading: true
    // Show the version loaded with this shell session, even when a linked
    // checkout changes on disk before the shell is restarted.
    watchChanges: false
    onLoaded: {
      try {
        var value = JSON.parse(text()).version
        root.pluginVersion = typeof value === "string" && value.length < 32 ? value : ""
      } catch (e) { root.pluginVersion = "" }
    }
  }

  onLevelChanged: hintShown = false
  onPuzzleChanged: hintShown = false
  onDayKeyChanged: hintShown = false
  onSyntaxColorsChanged: codeHighlightTimer.restart()

  IpcHandler {
    target: "community.rustling.editor"
    function show(): void { root.open(); root.openEditor() }
    function hide(): void { root.leaveEditor(); root.close() }
    function runTests(): void { root.runTests() }
  }

  // Keep the date while the editor is open: in daily mode it selects the
  // project file, and a new day must not redirect saves to another project.
  function open() { if (!editorOpen) today = new Date(); controller.show(); if (editorOpen) startLsp() }
  function close() {
    if (!saveEditor() && !draftKept) return
    if (editorOpen) rememberDraft()
    stopLsp(); controller.hide()
  }
  function toggle() { opened ? close() : open() }
  function canSwitchPuzzle() { return !testProc.running && !progressProc.running && !prepareProc.running && !openingEditor }
  function choosePuzzle(id) { if (hostWidget && canSwitchPuzzle()) hostWidget.setSelection(level, "path", id) }
  function nextChallenge() { if (nextPuzzle) choosePuzzle(nextPuzzle.id) }
  function chooseMode(nextMode) {
    if (hostWidget && canSwitchPuzzle() && nextMode !== mode)
      hostWidget.setSelection(level, nextMode, "")
  }
  function openEditor() {
    if (openingEditor || prepareProc.running) return
    openingEditor = true
    prepareProc.command = [helperPath, projectDay, level, puzzle.title, puzzle.description,
      puzzle.example, puzzle.source, puzzle.tests, "prepare", projectPuzzleId]
    prepareProc.running = true
  }
  function readDrafts() {
    draftLoadState = ""
    draftFile.reload()
    draftFile.waitForJob()
    if (draftLoadState === "missing") return {ok: true, data: Drafts.empty()}
    if (draftLoadState !== "loaded") return {ok: false, data: null}
    return Drafts.parse(draftFile.text())
  }
  function writeDrafts(data) {
    var text = JSON.stringify(data, null, 2) + "\n"
    draftSaveConfirmed = false
    draftFile.setText(text)
    draftFile.waitForJob()
    return draftSaveConfirmed
  }
  // Record the cursor and, when the editor differs from the saved file, the
  // unsaved text. Returns true only when the draft file holds this state.
  function rememberDraft() {
    if (!editorOpen || draftConflict !== "") return draftConflict === ""
    var current = readDrafts()
    if (!current.ok) return false
    var unsaved = editor.text !== savedText
    var result = Drafts.remember(current.data, projectKey, editor.cursorPosition,
      unsaved ? editor.text : null, unsaved ? savedText : null, new Date().toISOString())
    if (!result.data) return false
    return !result.changed || writeDrafts(result.data)
  }
  function restoreConflictDraft() {
    if (draftConflict === "" || testProc.running) return
    var text = draftConflict
    draftConflict = ""
    editor.text = text
    editor.cursorPosition = Math.min(editor.cursorPosition, text.length)
    runStatus = ""
    autosave.restart()
  }
  function discardConflictDraft() {
    if (draftConflict === "") return
    draftConflict = ""
    runStatus = rememberDraft() ? "" : strings.t("panel.draftUnavailable")
  }
  function saveEditor() {
    draftKept = false
    if (!editorOpen || editor.text === savedText) return true
    saveError = ""
    // FileView skips the write when its buffer already holds this text, which
    // is the case after a failed save. Resync from disk so the write is retried.
    var fullText = EditorSource.join(editor.text, hiddenTests)
    if (sourceFile.text() === fullText) { sourceFile.reload(); sourceFile.waitForJob() }
    saveConfirmed = false
    sourceFile.setText(fullText)
    sourceFile.waitForJob()
    if (saveError === "" && !saveConfirmed) saveError = "Could not save the puzzle file."
    if (saveError !== "") {
      draftKept = rememberDraft()
      runStatus = saveError + " " + strings.t(draftKept ? "panel.draftKept" : "panel.draftUnavailable")
      return false
    }
    savedText = editor.text
    if (runStatus.indexOf("Could not save") === 0) runStatus = ""
    rememberDraft()
    return true
  }
  function leaveEditor() {
    if (!saveEditor() && !draftKept) return false
    var status = draftKept ? runStatus : ""
    rememberDraft()
    stopLsp(); editorOpen = false; draftConflict = ""; runOutput = ""; runStatus = status
    today = new Date()
    return true
  }

  function startLsp() {
    if (bridgeProc.running) { if (!lspReady) restartLsp = true; return }
    restartLsp = false
    lspReady = false
    lspStatus = strings.t("panel.analyzing")
    bridgeProc.command = ["python3", bridgePath, projectPath]
    bridgeProc.running = true
  }
  function stopLsp() {
    restartLsp = false
    completionTimer.stop()
    completions = []
    completionKeyboardMode = false
    lspReady = false
    if (bridgeProc.running) bridgeProc.write('{"cmd":"shutdown"}\n')
  }
  function handleLspLine(line) {
    var message
    try { message = JSON.parse(line) } catch (e) { return }
    if (message.event === "ready") {
      lspReady = true
      lspStatus = ""
      bridgeProc.write(JSON.stringify({cmd: "open", text: editor.text}) + "\n")
    } else if (message.event === "completions" && message.seq === completionSeq && editorOpen) {
      completions = Array.isArray(message.items) ? message.items.slice(0, 6) : []
      selectedCompletion = 0
    } else if (message.event === "diagnostics") {
      diagnosticErrors = Number(message.errors) || 0
    } else if (message.event === "error" || message.event === "stopped") {
      lspReady = false
      lspStatus = message.code === "analyzer_missing"
        ? strings.t("panel.analyzerMissing") : strings.t("panel.analyzerUnavailable")
      completions = []
    }
  }
  function requestCompletion(force) {
    if (!editorOpen || !lspReady || !bridgeProc.running) return
    if (force) {
      completionTimer.stop()
      completionKeyboardMode = true
      completions = []
      selectedCompletion = 0
    }
    var before = editor.text.slice(0, editor.cursorPosition)
    var lines = before.split("\n")
    var last = lines[lines.length - 1]
    if (!force && !/[A-Za-z_][A-Za-z0-9_]*$/.test(last) && !/(\.|::)$/.test(last)) {
      completions = []
      return
    }
    completionSeq++
    bridgeProc.write(JSON.stringify({cmd: "update", text: editor.text,
      line: lines.length - 1, character: last.length, seq: completionSeq}) + "\n")
  }
  function offsetForPosition(position, source) {
    if (!position || !Number.isInteger(position.line) || !Number.isInteger(position.character)) return -1
    var lines = source.split("\n")
    if (position.line < 0 || position.line >= lines.length) return -1
    var offset = 0
    for (var i = 0; i < position.line; i++) offset += lines[i].length + 1
    return offset + Math.min(Math.max(0, position.character), lines[position.line].length)
  }
  function applyCompletion(item) {
    if (!item || typeof item.insert !== "string" || item.insert.length > 400) return
    var source = editor.text
    var start = -1
    var end = -1
    if (item.range) {
      start = offsetForPosition(item.range.start, source)
      end = offsetForPosition(item.range.end, source)
    }
    if (start < 0 || end < start) {
      var before = source.slice(0, editor.cursorPosition)
      var match = before.match(/[A-Za-z_][A-Za-z0-9_]*$/)
      start = editor.cursorPosition - (match ? match[0].length : 0)
      end = editor.cursorPosition
    }
    editor.text = source.slice(0, start) + item.insert + source.slice(end)
    editor.cursorPosition = start + item.insert.length
    completions = []
    completionTimer.stop()
    editor.forceActiveFocus()
    autosave.restart()
  }
  function changeIndent(dedent) {
    var source = editor.text
    var start = editor.selectionStart
    var end = editor.selectionEnd
    if (end === start && !dedent) {
      editor.insert(start, "    ")
      editor.cursorPosition = start + 4
      return
    }
    var first = source.lastIndexOf("\n", start - 1) + 1
    var lines = [first]
    if (end > start) {
      var position = first
      while (true) {
        var newline = source.indexOf("\n", position)
        if (newline < 0 || newline + 1 >= end) break
        position = newline + 1
        lines.push(position)
      }
    }
    var changed = 0
    var firstChange = 0
    for (var i = lines.length - 1; i >= 0; i--) {
      if (dedent) {
        var spaces = /^ {1,4}/.exec(source.slice(lines[i], lines[i] + 4))
        if (!spaces) continue
        editor.remove(lines[i], lines[i] + spaces[0].length)
        changed += spaces[0].length
        if (i === 0) firstChange = Math.min(spaces[0].length, start - first)
      } else {
        editor.insert(lines[i], "    ")
        changed += 4
        if (i === 0) firstChange = 4
      }
    }
    if (end > start) {
      editor.select(dedent ? start - firstChange : start + firstChange,
        dedent ? end - changed : end + changed)
    } else if (dedent) editor.cursorPosition = Math.max(first, start - firstChange)
    else editor.cursorPosition = start + 4
  }
  function runTests() {
    if (!editorOpen || testProc.running || progressProc.running) return
    if (!saveEditor()) { runStatus = saveError + " " + (level === "rustlings" ? "Exercise was not checked." : "Tests were not started."); return }
    runOutput = ""
    runStatus = level === "rustlings" ? "Checking exercise…" : "Running tests…"
    runningPuzzleId = puzzle.id
    runningProjectKey = projectKey
    testProc.command = [testsPath, projectDay, level, projectPuzzleId]
    testProc.running = true
  }
  function launch() {
    if (launchProc.running || !saveEditor()) return
    runStatus = ""
    launchProc.command = [helperPath, projectDay, level, puzzle.title,
      puzzle.description, puzzle.example, puzzle.source, puzzle.tests, "code", projectPuzzleId]
    launchProc.running = true
  }

  FileView {
    id: sourceFile
    path: root.projectPath + "/src/lib.rs"
    watchChanges: false
    printErrors: false
    atomicWrites: true
    blockWrites: true
    onSaved: root.saveConfirmed = true
    onSaveFailed: root.saveError = "Could not save the puzzle file."
    onLoaded: {
      if (!root.openingEditor) return
      var parts = EditorSource.split(text())
      var drafts = root.readDrafts()
      var draft = Drafts.restore(drafts.ok ? Drafts.entry(drafts.data, root.projectKey) : null, parts.source)
      root.savedText = parts.source
      root.hiddenTests = parts.hiddenTests
      root.draftConflict = draft.conflict || ""
      editor.text = draft.text
      editor.cursorPosition = draft.cursor
      root.editorOpen = true
      root.openingEditor = false
      if (!drafts.ok) root.runStatus = strings.t("panel.draftUnreadable")
      else if (draft.conflict !== null) root.runStatus = strings.t("panel.draftConflict")
      else if (draft.restored) { root.runStatus = strings.t("panel.draftRestored"); autosave.restart() }
      root.startLsp()
      Qt.callLater(function() { editor.forceActiveFocus() })
    }
    onLoadFailed: if (root.openingEditor) { root.openingEditor = false; root.runStatus = "Could not open the puzzle file." }
  }

  Process {
    id: prepareProc
    onExited: function(exitCode) {
      if (exitCode === 0) sourceFile.reload()
      else { root.openingEditor = false; root.runStatus = "Could not create the puzzle project." }
    }
  }

  Process {
    id: testProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.runOutput = String(text || "").slice(-20000)
    }
    onExited: function(exitCode) {
      if (exitCode === 0) {
        root.runStatus = root.level === "rustlings" ? "Exercise passed · saving progress…" : "Tests passed · saving progress…"
        progressProc.command = ["python3", root.progressPath, root.runningPuzzleId, root.runningProjectKey]
        progressProc.running = true
      } else root.runStatus = exitCode === 3
        ? strings.t(root.level === "rustlings" ? "panel.rustMissing" : "panel.cargoMissing")
        : (root.level === "rustlings" ? "Exercise did not pass" : "Tests did not pass")
      Qt.callLater(function() { if (root.editorOpen && root.opened) editor.forceActiveFocus() })
    }
  }

  Process {
    id: progressProc
    onExited: function(exitCode) {
      if (exitCode === 0) {
        progressFile.reload()
        root.runStatus = "Completed!"
      } else root.runStatus = (root.level === "rustlings" ? "Exercise passed" : "Tests passed")
        + ", but progress could not be saved. Check ~/.local/share/rustling/."
    }
  }

  Process {
    id: launchProc
    onExited: function(exitCode) {
      if (exitCode === 0) root.close()
      else if (exitCode === 10) root.runStatus = strings.t("panel.vscodeMissing")
      else if (exitCode === 11) root.runStatus = strings.t("panel.externalMissing")
      else root.runStatus = strings.t("panel.externalFailed")
    }
  }

  Process {
    id: bridgeProc
    stdinEnabled: true
    stdout: SplitParser { onRead: function(line) { root.handleLspLine(line) } }
    onExited: {
      root.lspReady = false
      if (root.restartLsp && root.opened && root.editorOpen) Qt.callLater(root.startLsp)
      else if (root.opened && root.editorOpen && root.lspStatus !== strings.t("panel.analyzerMissing"))
        root.lspStatus = strings.t("panel.analyzerUnavailable")
    }
  }

  Timer {
    id: codeHighlightTimer
    interval: 80
    onTriggered: {
      root.highlightedHtml = RustSyntax.toHtml(editor.text, root.syntaxColors)
      root.lineNumberText = RustSyntax.lineNumbers(editor.text)
    }
  }

  Timer {
    id: completionTimer
    interval: 280
    onTriggered: root.requestCompletion(false)
  }

  Timer {
    id: draftTimer
    interval: 1500
    onTriggered: root.rememberDraft()
  }

  Timer {
    id: autosave
    interval: 600
    onTriggered: root.saveEditor()
  }

  // The debounced autosave waits for a pause in typing; this bounds how much
  // continuous typing can be lost if the shell stops unexpectedly.
  Timer {
    id: autosaveDeadline
    interval: 3000
    onTriggered: root.saveEditor()
  }

  // A shell restart or reload destroys the panel: save the file, or keep a
  // draft when that fails, before the editor goes away.
  Component.onDestruction: if (editorOpen) { saveEditor(); rememberDraft() }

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
      id: content
      implicitHeight: column.implicitHeight
      anchors.fill: parent
      focus: true
      Keys.onEscapePressed: root.close()

      Column {
        id: column
        width: parent.width
        spacing: Style.space(12)

        Text {
          textFormat: Text.PlainText
          text: strings.t("panel.title") + "  ·  " + root.dayKey
          color: Commons.Color.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        Text {
          visible: root.pluginVersion !== ""
          textFormat: Text.PlainText
          text: strings.t("panel.version").replace("%1", root.pluginVersion)
          color: Commons.Color.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        Text {
          visible: !root.editorOpen
          textFormat: Text.PlainText
          text: strings.t("panel.level")
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        Flow {
          visible: !root.editorOpen
          width: parent.width
          spacing: Style.space(5)
          Repeater {
            model: Puzzles.levels
            Button {
              required property string modelData
              text: strings.t("level." + modelData)
              selected: root.level === modelData
              fontSize: Style.font.body
              onClicked: root.hostWidget.setLevel(modelData)
            }
          }
        }

        Row {
          visible: !root.editorOpen
          spacing: Style.space(8)
          Button { text: "Learning path"; selected: root.mode === "path"; onClicked: root.chooseMode("path") }
          Button { visible: root.level !== "rustlings"; text: "Daily"; selected: root.mode === "daily"; onClicked: root.chooseMode("daily") }
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: root.completedCount + " / " + root.levelPuzzles.length + " completed in " + strings.t("level." + root.level)
          color: Commons.Color.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        Controls.ScrollView {
          visible: root.mode === "path" && !root.editorOpen
          width: parent.width
          height: Style.space(Math.min(150, 34 * root.levelPuzzles.length))
          clip: true
          Column {
            width: parent.width
            spacing: Style.space(2)
            Repeater {
              model: root.levelPuzzles
              Button {
                required property var modelData
                width: parent.width
                leftAlign: true
                selected: root.puzzle.id === modelData.id
                text: (Progress.completed(root.progress, modelData.id) ? "✓  " : "○  ")
                  + modelData.title + " · " + modelData.topic
                onClicked: root.choosePuzzle(modelData.id)
              }
            }
          }
        }

        Text {
          visible: root.puzzleComplete
          textFormat: Text.PlainText
          text: "✓ Completed"
          color: Commons.Color.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        Row {
          visible: root.puzzleComplete && root.nextPuzzle !== null
          spacing: Style.space(8)
          Button { text: "Next puzzle: " + (root.nextPuzzle ? root.nextPuzzle.title : ""); selected: true; onClicked: root.nextChallenge() }
        }

        Text {
          visible: root.completedCount === root.levelPuzzles.length
          textFormat: Text.PlainText
          text: "Level complete. Choose another level or revisit a puzzle above."
          color: Commons.Color.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: root.puzzle.title
          wrapMode: Text.WordWrap
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.title
        }

        Text {
          width: parent.width
          textFormat: Text.RichText
          text: RustSyntax.toProseHtml(strings.t("panel.learningGoal").replace("%1", root.puzzle.goal), root.syntaxColors)
          wrapMode: Text.WordWrap
          color: Commons.Color.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        Text {
          visible: !root.editorOpen
          width: parent.width
          textFormat: Text.RichText
          text: RustSyntax.toProseHtml(root.puzzle.description, root.syntaxColors)
          wrapMode: Text.WordWrap
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        Controls.ScrollView {
          visible: !!root.puzzle.theory
          width: parent.width
          height: Style.space(root.editorOpen ? 105 : 150)
          clip: true
          Controls.TextArea {
            text: RustSyntax.toProseHtml(root.puzzle.theory || "", root.syntaxColors)
            readOnly: true
            textFormat: TextEdit.RichText
            wrapMode: TextEdit.Wrap
            color: Commons.Color.foreground
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }
        }

        Text {
          visible: !root.editorOpen
          width: parent.width
          textFormat: Text.RichText
          text: RustSyntax.toProseHtml(strings.t(root.level === "rustlings" ? "panel.source" : "panel.example") + ":  " + root.puzzle.example, root.syntaxColors)
          wrapMode: Text.WrapAnywhere
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        Text {
          visible: root.hintShown && (!root.editorOpen || root.level === "foundations" || root.level === "rustlings")
          width: parent.width
          textFormat: Text.RichText
          text: RustSyntax.toProseHtml(strings.t("panel.hint") + ":  " + root.puzzle.hint, root.syntaxColors)
          wrapMode: Text.WordWrap
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        Row {
          visible: !root.editorOpen
          spacing: Style.space(8)
          Button {
            text: root.hintShown ? strings.t("panel.hideHint") : strings.t("panel.showHint")
            onClicked: root.hintShown = !root.hintShown
          }
          Button {
            text: strings.t("panel.edit")
            selected: true
            onClicked: root.openEditor()
          }
          Button {
            text: strings.t("panel.open")
            enabled: !launchProc.running
            onClicked: root.launch()
          }
        }

        Text {
          visible: !root.editorOpen
          width: parent.width
          textFormat: Text.PlainText
          text: strings.t(root.level === "rustlings" ? "panel.compileCheck" : "panel.tests")
          wrapMode: Text.WordWrap
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          opacity: 0.7
        }

        Column {
          visible: root.editorOpen
          width: parent.width
          spacing: Style.space(8)

          Text {
            width: parent.width
            textFormat: Text.RichText
            text: RustSyntax.toProseHtml(root.puzzle.description, root.syntaxColors)
            wrapMode: Text.WordWrap
            color: Commons.Color.foreground
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }

          Controls.ScrollView {
            id: codeScroll
            width: parent.width
            height: Style.space(Math.max(100, (root.level === "foundations" ? 260 : 300) -
              (root.runOutput !== "" ? 120 : 0) - (root.hintShown && (root.level === "foundations" || root.level === "rustlings") ? 60 : 0)))
            clip: true
            background: Rectangle { color: Commons.Color.background; radius: Style.cornerRadius }

            Controls.TextArea {
              id: editor
              readOnly: testProc.running || root.draftConflict !== ""
              activeFocusOnTab: false
              Keys.priority: Keys.BeforeItem
              textFormat: TextEdit.PlainText
              wrapMode: TextEdit.NoWrap
              font.family: "JetBrainsMono Nerd Font"
              font.pixelSize: Style.font.body
              color: root.highlightedHtml === "" ? Commons.Color.foreground : "transparent"
              selectionColor: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g,
                Commons.Color.accent.b, 0.28)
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
                  enabled: false
                  readOnly: true
                  textFormat: TextEdit.RichText
                  wrapMode: TextEdit.NoWrap
                  text: root.highlightedHtml
                  font.family: editor.font.family
                  font.pixelSize: editor.font.pixelSize
                  color: Commons.Color.foreground
                  leftPadding: editor.leftPadding
                  rightPadding: editor.rightPadding
                  topPadding: editor.topPadding
                  bottomPadding: editor.bottomPadding
                }

                TextEdit {
                  x: 0
                  y: -codeScroll.contentItem.contentY
                  width: Style.space(39)
                  height: Math.max(parent.height, implicitHeight)
                  enabled: false
                  readOnly: true
                  textFormat: TextEdit.PlainText
                  wrapMode: TextEdit.NoWrap
                  text: root.lineNumberText
                  font.family: editor.font.family
                  font.pixelSize: editor.font.pixelSize
                  color: root.lightCodeTheme ? "#4b5563" : "#aab4c0"
                  horizontalAlignment: Text.AlignRight
                  rightPadding: Style.space(5)
                  topPadding: editor.topPadding
                }

                Rectangle {
                  x: Style.space(42)
                  width: 1
                  height: parent.height
                  color: root.lightCodeTheme ? "#4b5563" : "#aab4c0"
                  opacity: 0.45
                }
              }
              onTextChanged: {
                codeHighlightTimer.restart()
                if (root.editorOpen && text !== root.savedText) {
                  autosave.restart()
                  if (!autosaveDeadline.running) autosaveDeadline.start()
                  root.completions = []
                  root.completionKeyboardMode = false
                  completionTimer.restart()
                }
              }
              onCursorPositionChanged: {
                if (root.editorOpen) {
                  draftTimer.restart()
                  root.completions = []
                  root.completionKeyboardMode = false
                  root.completionSeq++
                }
              }
              Keys.onPressed: function(event) {
                if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Space) {
                  root.requestCompletion(true); event.accepted = true
                } else if (root.completionKeyboardMode && root.completions.length > 0 && event.key === Qt.Key_Down) {
                  root.selectedCompletion = (root.selectedCompletion + 1) % root.completions.length
                  event.accepted = true
                } else if (root.completionKeyboardMode && root.completions.length > 0 && event.key === Qt.Key_Up) {
                  root.selectedCompletion = (root.selectedCompletion + root.completions.length - 1) % root.completions.length
                  event.accepted = true
                } else if (root.completionKeyboardMode && root.completions.length > 0 && event.key === Qt.Key_Return) {
                  root.applyCompletion(root.completions[root.selectedCompletion]); event.accepted = true
                } else if (root.completions.length > 0 && event.key === Qt.Key_Escape) {
                  root.completions = []; root.completionKeyboardMode = false
                  root.completionSeq++; event.accepted = true
                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_S) {
                  root.saveEditor(); event.accepted = true
                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Return) {
                  root.runTests(); event.accepted = true
                }
              }
              Keys.onTabPressed: function(event) {
                root.changeIndent(!!(event.modifiers & Qt.ShiftModifier))
                event.accepted = true
              }
              Keys.onBacktabPressed: function(event) {
                root.changeIndent(true)
                event.accepted = true
              }
            }
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.lspStatus !== "" ? root.lspStatus : strings.t("panel.completionShortcut")
            color: Commons.Color.muted
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }

          Column {
            visible: root.completions.length > 0
            width: parent.width
            spacing: Style.space(2)
            Repeater {
              model: root.completions
              Button {
                required property var modelData
                required property int index
                width: parent.width
                leftAlign: true
                selected: root.selectedCompletion === index
                text: modelData.label + (modelData.detail ? "  ·  " + modelData.detail : "")
                onClicked: root.applyCompletion(modelData)
              }
            }
          }

          Row {
            visible: root.draftConflict !== ""
            spacing: Style.space(8)
            Button { text: strings.t("panel.restoreDraft"); selected: true; onClicked: root.restoreConflictDraft() }
            Button { text: strings.t("panel.discardDraft"); onClicked: root.discardConflictDraft() }
          }

          Row {
            spacing: Style.space(8)
            Button { text: strings.t("panel.back"); onClicked: root.leaveEditor() }
            Button {
              visible: root.level === "foundations" || root.level === "rustlings"
              text: root.hintShown ? strings.t("panel.hideHint") : strings.t("panel.showHint")
              onClicked: root.hintShown = !root.hintShown
            }
            Button { text: strings.t("panel.save"); onClicked: root.saveEditor() }
            Button { text: strings.t(root.level === "rustlings" ? "panel.check" : "panel.run"); selected: true; enabled: !testProc.running && !progressProc.running; onClicked: root.runTests() }
            Button { text: strings.t("panel.open"); enabled: !launchProc.running; onClicked: root.launch() }
          }

          Controls.ScrollView {
            visible: root.runOutput !== ""
            width: parent.width
            height: Style.space(120)
            clip: true
            background: Rectangle { color: Commons.Color.background; radius: Style.cornerRadius }
            Controls.TextArea {
              text: root.runOutput
              readOnly: true
              activeFocusOnPress: false
              activeFocusOnTab: false
              textFormat: TextEdit.PlainText
              wrapMode: TextEdit.Wrap
              font.family: "JetBrainsMono Nerd Font"
              font.pixelSize: Style.font.body
              color: Commons.Color.foreground
            }
          }
        }

        Text {
          visible: root.runStatus !== ""
          textFormat: Text.PlainText
          text: root.runStatus
          color: Commons.Color.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }
      }
    }
  }
}
