# UN/ECE Rec 20 mit Rec 21, Revision 11e, Peppol BIS Billing Mai 2026.
# https://docs.peppol.eu/poacc/billing/3.0/codelist/UNECERec20/
class StandardUnits
  # ZZ ist für beiderseits vereinbarte Einheiten reserviert.
  ENGLISH = JSON.parse(Rails.root.join("config/unece_units.json").read).except("ZZ").freeze
  # Einzahl, Mehrzahl (falls abweichend), weitere Suchbegriffe
  GERMAN = {
    "C62" => [ "Stück", nil, "Stk", "Stk." ], "HUR" => [ "Stunde", "Stunden", "Std", "Std.", "h" ],
    "DAY" => [ "Tag", "Tage" ], "MON" => [ "Monat", "Monate" ], "ANN" => [ "Jahr", "Jahre" ],
    "LS" => [ "Pauschal", nil, "Pauschale" ], "MIN" => [ "Minute", "Minuten" ],
    "SEC" => [ "Sekunde", "Sekunden", "s" ], "WEE" => [ "Woche", "Wochen" ],
    "QAN" => [ "Quartal", "Quartale", "Vierteljahr" ], "SAN" => [ "Halbjahr", "Halbjahre" ],
    "E49" => [ "Arbeitstag", "Arbeitstage" ], "E48" => [ "Leistungseinheit", "Leistungseinheiten" ],
    "E51" => [ "Auftrag", "Aufträge" ], "E54" => [ "Fahrt", "Fahrten" ],
    "IE" => [ "Person", "Personen" ], "ZP" => [ "Seite", "Seiten" ],
    "MTR" => [ "Meter", nil ], "CMT" => [ "Zentimeter", nil ],
    "MMT" => [ "Millimeter", nil ], "KMT" => [ "Kilometer", nil ],
    "MTK" => [ "Quadratmeter", nil, "m2", "qm" ], "MTQ" => [ "Kubikmeter", nil, "m3", "cbm" ],
    "CMK" => [ "Quadratzentimeter", nil, "cm2" ], "KMK" => [ "Quadratkilometer", nil, "km2" ],
    "KGM" => [ "Kilogramm", nil, "Kilo" ], "GRM" => [ "Gramm", nil ],
    "MGM" => [ "Milligramm", nil ], "TNE" => [ "Tonne", "Tonnen" ],
    "LTR" => [ "Liter", nil ], "MLT" => [ "Milliliter", nil ],
    "CLT" => [ "Zentiliter", nil ], "HLT" => [ "Hektoliter", nil ],
    "KWH" => [ "Kilowattstunde", "Kilowattstunden" ], "KWT" => [ "Kilowatt", nil ],
    "WTT" => [ "Watt", nil ], "P1" => [ "Prozent", nil ],
    "XPK" => [ "Paket", "Pakete" ], "XPX" => [ "Palette", "Paletten" ],
    "XCT" => [ "Karton", "Kartons" ], "XBX" => [ "Box", "Boxen" ],
    "XRO" => [ "Rolle", "Rollen" ], "PR" => [ "Paar", "Paare" ], "SET" => [ "Set", "Sets" ],
    "DZN" => [ "Dutzend" ], "2P" => [ "Kilobyte", nil, "KB" ], "4L" => [ "Megabyte", nil, "MB" ],
    "E34" => [ "Gigabyte", nil, "GB" ], "E35" => [ "Terabyte", nil, "TB" ]
  }.freeze
  # Übliche Maßzeichen für die Position. Der ausgeschriebene Name bleibt in der Suche.
  SYMBOLS = {
    "MTR" => "m", "CMT" => "cm", "MMT" => "mm", "KMT" => "km",
    "MTK" => "m²", "MTQ" => "m³", "CMK" => "cm²", "KMK" => "km²",
    "KGM" => "kg", "GRM" => "g", "MGM" => "mg", "TNE" => "t",
    "LTR" => "l", "MLT" => "ml", "CLT" => "cl", "HLT" => "hl",
    "KWH" => "kWh", "KWT" => "kW", "WTT" => "W", "P1" => "%"
  }.freeze
  LABELS = ENGLISH.merge(GERMAN.transform_values(&:first)).merge(SYMBOLS).freeze
  PLURALS = GERMAN.except(*SYMBOLS.keys).transform_values(&:second).compact.freeze
  TERMS = LABELS.to_h { |code, label| [ code, [ label, code, *GERMAN[code], ENGLISH.fetch(code) ].compact.uniq ] }.freeze
  SUGGESTIONS = TERMS.to_h do |code, terms|
    label = LABELS.fetch(code)
    title = SYMBOLS.key?(code) ? "#{GERMAN.fetch(code).first} (#{label})" : label
    [ code, { label: label, title: title, terms: terms } ]
  end.freeze
  INDEX = TERMS.each_with_object({}) do |(code, terms), index|
    terms.each { |term| (index[term.downcase] ||= []) << code }
  end.freeze

  def self.matches(text)
    INDEX.fetch(text.downcase, []).uniq
  end
end
