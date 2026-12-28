# Prüft den Umsatz gegen die Grenzen der Kleinunternehmerregelung (§ 19 UStG):
# höchstens 25.000 € im Vorjahr und höchstens 100.000 € im laufenden Jahr.
class RevenueLimits
  PREVIOUS_YEAR_LIMIT = Steuerwerte::KLEINUNTERNEHMER_VORJAHRESGRENZE
  CURRENT_YEAR_LIMIT = Steuerwerte::KLEINUNTERNEHMER_LAUFENDE_GRENZE
  NOTICE_FROM = 20_000
  Notice = Data.define(:level, :title, :text)

  def initialize(workspace, today: Date.current)
    @workspace = workspace
    @today = today
  end

  def revenue(year)
    return 0 unless @workspace

    @workspace.invoices.where(issued_on: Date.new(year, 1, 1)..Date.new(year, 12, 31), tax_mode: "small_business")
              .includes(:invoice_lines).sum(&:payment_total_in_euros)
  end

  def current_revenue = revenue(@today.year)

  # Gibt nur dann einen Hinweis zurück, wenn er für die Nutzerin oder den Nutzer gerade relevant ist.
  def notice
    current = current_revenue
    previous = revenue(@today.year - 1)

    if current > CURRENT_YEAR_LIMIT
      Notice.new(:alert, "Rechnungssumme über 100.000 €",
        "Prüfe umgehend, ob und mit welchem Umsatz die Kleinunternehmerregelung für dich endet. Kläre vor der nächsten Rechnung, wie du die betreffenden Umsätze behandeln musst.")
    elsif previous > PREVIOUS_YEAR_LIMIT
      Notice.new(:alert, "Rechnungssumme im Vorjahr über 25.000 €",
        "Prüfe vor der nächsten Rechnung deinen maßgeblichen Gesamtumsatz im Vorjahr. Lag er über 25.000 €, kannst du die Kleinunternehmerregelung in diesem Jahr nicht anwenden.")
    elsif current > PREVIOUS_YEAR_LIMIT
      Notice.new(:warning, "Rechnungssumme über 25.000 €",
        "Im Gründungsjahr gilt bereits die Grenze von 25.000 €. Prüfe deinen Gesamtumsatz für dieses Jahr und die Voraussetzungen für das nächste Jahr.")
    elsif current >= NOTICE_FROM
      Notice.new(:info, "Umsatzgrenze von 25.000 € im Blick behalten",
        "Die erfassten Rechnungen ergeben dieses Jahr rund #{format_euro(current)}. Prüfe deinen Gesamtumsatz, besonders wenn du gerade gegründet hast.")
    end
  end

  private

  def format_euro(value)
    ActiveSupport::NumberHelper.number_to_currency(value, unit: "€", format: "%n %u", locale: :de, precision: 0)
  end
end
