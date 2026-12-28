class PagesController < ApplicationController
  def home
  end

  def gruendungskosten
  end

  def gewerbeanmeldung
  end

  def vorteile
  end

  def datenschutz
  end

  def hilfe
  end

  def nutzung
  end

  def neuigkeiten
  end

  def kontakt
  end

  def beispielbetrieb
    @received = params[:bezahlt] == "1"
    @income = 900.to_d + (@received ? 300.to_d : 0.to_d)
    @phone = BookkeepingEntry.new(kind: "expense", category: "expense_phone", amount: 50, business_percent: 60)
    @expenses = 60.to_d + @phone.deductible_amount
  end

  def spenden
  end

  def e_invoice_viewer
  end
end
