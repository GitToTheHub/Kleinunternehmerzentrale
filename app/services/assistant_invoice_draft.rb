class AssistantInvoiceDraft
  class InvalidInput < StandardError; end

  def self.create!(workspace, request_id:, customer_id:, service_on:, lines:, title: nil, issued_on: nil, service_until_on: nil)
    unless request_id.is_a?(String) && request_id.match?(/\A[a-zA-Z0-9_-]{16,80}\z/)
      raise InvalidInput, "Die Anfrage-ID muss aus 16 bis 80 Buchstaben, Ziffern, Bindestrichen oder Unterstrichen bestehen."
    end

    workspace.with_lock do
      draft = workspace.invoice_drafts.find_or_initialize_by(form_token: "assistant-#{request_id}")
      raise InvalidInput, "Dieser Entwurf wurde bereits abgeschlossen oder verworfen." unless draft.active?
      next draft if draft.persisted?

      customer = workspace.customers.find_by(id: customer_id) if customer_id.is_a?(Integer) && customer_id.positive?
      raise InvalidInput, "Wähle einen gespeicherten Kunden aus deinem Bereich." unless customer

      issued_date = issued_on.nil? ? Date.current : date!(issued_on, "Rechnungsdatum")
      service_date = date!(service_on, "Leistungsdatum")
      service_end = date!(service_until_on, "Ende des Leistungszeitraums") unless service_until_on.nil?
      if service_end && service_end <= service_date
        raise InvalidInput, "Das Ende des Leistungszeitraums muss nach dem Beginn liegen."
      end
      profile = BusinessProfile.for(workspace)
      if profile.tax_mode == "standard"
        raise InvalidInput, "Die Anbindung unterstützt derzeit nur Kleinunternehmerrechnungen."
      end

      unless lines.is_a?(Array) && lines.size.between?(1, 50)
        raise InvalidInput, "Gib zwischen einer und 50 Rechnungspositionen an."
      end

      positions = lines.each_with_index.to_h do |input, index|
        [ index.to_s, position!(workspace, input, index + 1) ]
      end

      draft.update!(
        data: profile.invoice_attributes.merge(customer.form_values).merge(
          customer_id: customer.id, title: plain_text!(title, "Rechnungstitel", optional: true),
          issued_on: issued_date.iso8601, service_on: service_date.iso8601,
          service_until_on: service_end&.iso8601,
          payment_due_on: customer.payment_due_days && (issued_date + customer.payment_due_days).iso8601,
          tax_mode: "small_business", currency: "EUR", billing_kind: "regular",
          invoice_lines_attributes: positions
        )
      )
      draft
    end
  end

  def self.position!(workspace, input, number)
    unless input.is_a?(Hash) && input["unit_price"].is_a?(String) && workspace.invoice_units.key?(input["unit_code"])
      raise InvalidInput, "Position #{number}: Gib einen Preis und eine aktivierte Einheit an."
    end

    unit = input.fetch("unit_code")
    quantity = unit == "LS" ? "1" : input["quantity"]
    unless quantity.is_a?(String) && quantity.match?(/\A\d+(?:[.,]\d{1,3})?\z/)
      raise InvalidInput, "Position #{number}: Gib eine Menge mit höchstens drei Nachkommastellen an."
    end

    invoice = workspace.invoices.new
    line = invoice.invoice_lines.build(
      description: plain_text!(input["description"], "Titel von Position #{number}"),
      quantity: quantity.tr(",", "."), unit_code: unit, unit_price: input.fetch("unit_price"), tax_rate: 0
    )
    unless line.valid?
      raise InvalidInput, "Position #{number}: #{line.errors.full_messages.to_sentence}"
    end

    {
      "description" => line.description, "unit_code" => line.unit_code, "quantity" => line.quantity.to_s("F"),
      "unit_price" => line.unit_price.to_s("F"), "tax_rate" => "0"
    }
  end

  def self.date!(value, label)
    unless value.is_a?(String) && value.match?(/\A[0-9]{4}-[0-9]{2}-[0-9]{2}\z/) && !value.start_with?("0000")
      raise InvalidInput, "#{label}: Verwende das Format JJJJ-MM-TT."
    end

    Date.iso8601(value)
  rescue Date::Error
    raise InvalidInput, "#{label}: Gib ein gültiges Datum ein."
  end

  def self.plain_text!(value, label, optional: false)
    return if optional && value.nil?
    unless value.is_a?(String) && value.strip.present? && value.size <= 255 && !value.match?(/[[:cntrl:]]/)
      raise InvalidInput, "#{label}: Gib einen einzeiligen Text mit höchstens 255 Zeichen ein."
    end

    value.strip
  end

  private_class_method :position!, :date!, :plain_text!
end
