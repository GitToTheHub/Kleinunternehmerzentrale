// Only the balance fields needed for reconciliation leave this parser.
const columns = ["balance_transaction_id", "reporting_category", "currency", "gross", "fee", "net", "created", "available_on"]
const optional = ["charge_id", "payment_intent_id"]

function* records(text, separator) {
  let row = [], field = "", quoted = false, closed = false
  for (let i = 0; i <= text.length; i++) {
    const char = text[i] ?? "\n"
    if (quoted) {
      if (char !== '"') field += char
      else if (text[i + 1] === '"') { field += '"'; i++ }
      else { quoted = false; closed = true }
    } else if (char === separator || char === "\n" || char === "\r") {
      row.push(field.trim())
      field = ""
      closed = false
      if (row.length > 500) throw new Error("Zu viele Spalten im Bericht.")
      if (char !== separator) {
        if (row.length > 1 || row[0]) yield row
        row = []
      }
    } else if (char === '"' && !field && !closed) quoted = true
    else if (char === '"' || closed) throw new Error("Die CSV enthält ungültige Anführungszeichen.")
    else field += char
  }
  if (quoted) throw new Error("Die CSV endet mitten in einem Feld.")
}

export function readStripeReport(source, rules = {}) {
  const patterns = Object.entries(rules).map(([name, pattern]) => [name, new RegExp(pattern, "i")])
  const text = source.replace(/^\uFEFF/, "")
  const header = text.split(/[\r\n]/, 1)[0]
  const recordsIterator = records(text, header.includes(";") ? ";" : ",")
  const names = recordsIterator.next().value?.map(name => name.toLowerCase().replaceAll(" ", "_")) || []
  const missing = columns.filter(key => !names.includes(key))
  if (missing.length) throw new Error("Bitte lade die Saldoänderungen mit Einzeltransaktionen. Fehlende Spalten: " + missing.join(", "))
  if (new Set(names).size !== names.length) throw new Error("Der Bericht enthält doppelte Spalten.")
  const selected = columns.concat(optional.filter(key => names.includes(key)))
  const result = []
  for (const fields of recordsIterator) {
    if (fields.length !== names.length) throw new Error(`Datensatz ${result.length + 1}: Die Spaltenzahl stimmt nicht.`)
    if (result.length >= 200) throw new Error("Mehr als 200 Vorgänge. Wähle bei Stripe bitte einen kürzeren Zeitraum.")
    const row = Object.fromEntries(selected.map(key => [key, fields[names.indexOf(key)]]))
    const description = fields[names.indexOf("description")] || ""
    if (/^Radar\b/i.test(description)) row.radar = true
    const matches = patterns.filter(([, pattern]) => pattern.test(description))
    if (matches.length) row.hint = matches.length === 1 ? matches[0][0] : "unclear"
    result.push(row)
  }
  if (!result.length) throw new Error("Der Bericht enthält keine Einzeltransaktionen.")
  return result
}
