.pragma library

function algorithmLabel(value) {
  if (value === "classic") return "Classic"
  if (value === "rnnoise") return "RNNoise"
  if (value === "off") return "Off"
  return "Automatic"
}

function suppressionPercent(db) {
  var value = Number(db)
  if (!isFinite(value)) return 0
  return Math.max(0, Math.min(100, value))
}
