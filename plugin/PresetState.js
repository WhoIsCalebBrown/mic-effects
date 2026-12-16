.pragma library

// Compare only the settings a preset owns. This keeps unrelated daemon fields
// from changing identity while still clearing selection when an owned value moves.
function equalValue(a, b, field) {
  if (a === b) return true
  if (typeof a === "number" && typeof b === "number") {
    var tolerance = field === "freq" ? 0.5 : field === "gain" ? 0.05 : field === "q" ? 0.005 : 0.0001
    return Math.abs(a - b) <= tolerance
  }
  if (a === null || b === null || typeof a !== typeof b) return false
  if (typeof a !== "object") return false
  var ak = Object.keys(a).sort(), bk = Object.keys(b).sort()
  if (ak.length !== bk.length) return false
  for (var i = 0; i < ak.length; i++)
    if (ak[i] !== bk[i] || !equalValue(a[ak[i]], b[bk[i]], ak[i])) return false
  return true
}
function filter(items, query) {
  var q = String(query || "").trim().toLowerCase()
  if (!q) return items.slice()
  return items.filter(function(item) {
    return (String(item.label || "") + " " + String(item.description || "")).toLowerCase().indexOf(q) >= 0
  })
}
function favouritesFirst(items, favourites) {
  var keys = favourites || []
  // QML's Array.sort can scramble equal items in larger banks.
  var pinned = [], rest = []
  for (var item of items) {
    if (keys.indexOf(item.key) >= 0) pinned.push(item)
    else rest.push(item)
  }
  return pinned.concat(rest)
}
function pushHistory(stack, settings) {
  var out = stack.slice()
  out.unshift(JSON.parse(JSON.stringify(settings || {})))
  if (out.length > 30) out.length = 30
  return out
}
function matches(expected, live) {
  if (!expected || !live) return false
  for (var key in expected) {
    if (!equalValue(expected[key], live[key])) return false
  }
  return true
}
function match(factories, users, live) {
  for (var i = 0; i < users.length; i++)
    if (matches(users[i].settings, live)) return users[i].key
  for (var j = 0; j < factories.length; j++)
    if (matches(factories[j].set, live)) return factories[j].key
  return ""
}
