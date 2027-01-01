# Guided choices only supply editable defaults. The usual booking rules still apply.
module BookingGuide
  TOPICS = {
    "hosting" => "Serverkosten & Hosting",
    "mobile" => "Handyvertrag",
    "phone" => "Smartphone",
    "computer" => "Computer/Laptop",
    "software" => "Software-Abo",
    "private" => "Privat bezahlt",
    "advance" => "Geld vorgestreckt",
    "payments" => "Zahlungsdienste"
  }.freeze

  EXPENSES = {
    "hosting" => [ "expense_it", "Webhosting" ],
    "server" => [ "expense_it", "Servermiete" ],
    "domain" => [ "expense_it", "Laufende Domainkosten" ],
    "internet" => [ "expense_phone", "Internetanschluss oder Telefon" ],
    "mobile" => [ "expense_phone", "Handyvertrag" ],
    "software" => [ "expense_it", "Software-Abo" ],
    "repair" => [ "expense_it", "Computerreparatur" ],
    "insurance" => [ "expense_insurance", "Geräteversicherung" ]
  }.freeze

  DEVICES = { "phone" => "Smartphone", "computer" => "Computer" }.freeze
end
