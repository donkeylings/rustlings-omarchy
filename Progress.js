.pragma library

function completed(progress, id) {
  return !!(progress && progress.completed && Object.prototype.hasOwnProperty.call(progress.completed, id))
}

function count(progress, puzzles) {
  return puzzles.filter(function(p) { return completed(progress, p.id) }).length
}

function selected(puzzles, id, progress) {
  for (var i = 0; i < puzzles.length; i++) if (puzzles[i].id === id) return puzzles[i]
  for (var j = 0; j < puzzles.length; j++) if (!completed(progress, puzzles[j].id)) return puzzles[j]
  return puzzles[0]
}

function next(puzzles, currentId, progress) {
  var start = puzzles.findIndex(function(p) { return p.id === currentId })
  for (var i = 1; i <= puzzles.length; i++) {
    var candidate = puzzles[(start + i + puzzles.length) % puzzles.length]
    if (!completed(progress, candidate.id)) return candidate
  }
  return null
}

function projectKey(mode, day, level, puzzle, progress) {
  if (mode === "daily") return day + "-" + level
  var record = progress && progress.completed && progress.completed[puzzle.id]
  var key = record && record.project
  if (typeof key === "string" && (new RegExp("^\\d{4}-\\d{2}-\\d{2}-" + level + "$").test(key)
      || key === "puzzles/" + puzzle.id)) return key
  return "puzzles/" + puzzle.id
}
