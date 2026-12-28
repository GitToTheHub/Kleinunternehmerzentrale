# Eigene Bezeichnungen bleiben nach dem Ausblenden für frühere Belege erhalten.
class InvoiceUnits
  class Invalid < StandardError; end

  def initialize(workspace)
    @workspace = workspace
  end

  def change(operation, code: nil, name: nil, plural: nil)
    codes = @workspace.invoice_units.keys
    case operation
    when "add"
      raise Invalid, "Gib eine Einheit ein." if code.blank? && name.blank?
      selection(codes + [ code ], name: name, plural: plural)
    when "remove"
      remaining = codes - [ code ]
      raise Invalid, "Füge zuerst eine andere Einheit hinzu." if remaining.empty?
      selection(remaining)
    else
      raise Invalid, "Unbekannte Änderung."
    end
  end

  def selection(codes, name: nil, plural: nil)
    custom = @workspace.custom_units.dup
    codes = codes.compact_blank.uniq
    unless (codes - StandardUnits::LABELS.keys - custom.keys).empty?
      raise Invalid, "Wähle mindestens eine gültige Einheit."
    end

    name, plural = [ name, plural ].map { |text| text.to_s.squish }
    if name.present? || plural.present?
      raise Invalid, "Gib eine Bezeichnung für die Einheit ein." if name.empty?
      matches = StandardUnits.matches(name)
      if matches.many?
        raise Invalid, "Mehrere Einheiten passen. Wähle einen Vorschlag aus."
      elsif matches.one?
        codes |= matches
      else
        add_custom_unit(codes, custom, name, plural)
      end
    end
    raise Invalid, "Wähle mindestens eine gültige Einheit." if codes.empty?

    settings = { "units" => codes }
    settings["custom_units"] = custom if custom.any?
    settings
  end

  private
    def add_custom_unit(codes, custom, name, plural)
      unless [ name, plural ].compact_blank.all? { |text| text.length <= 32 && text.match?(/\A[[:alnum:]][[:alnum:] .%²³°_+()\/-]*\z/) }
        raise Invalid, "Verwende eine kurze Bezeichnung mit höchstens 32 Zeichen, zum Beispiel Lizenz."
      end
      labels = custom.values.flat_map(&:values)
      if [ name, plural ].compact_blank.any? { |label| StandardUnits.matches(label).any? || labels.any? { |existing| existing.casecmp?(label) } }
        raise Invalid, "Diese Einheit ist bereits vorhanden. Wähle sie in der Liste aus."
      end
      code = "custom_#{SecureRandom.hex(10)}"
      custom[code] = { "name" => name, "plural" => plural.presence || name }
      codes << code
    end
end
