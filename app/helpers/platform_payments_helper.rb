module PlatformPaymentsHelper
  def platform_icon(provider)
    case provider
    when "stripe" then render "shared/platform_icons/stripe"
    when "paypal" then render "shared/platform_icons/paypal"
    when "github" then render "shared/platform_icons/github"
    when "ebay" then render "shared/platform_icons/ebay"
    end
  end

  def platform_timing(provider)
    {
      "paypal" => "Prüfe die Gutschrift in PayPal. Ist das Geld verfügbar, zählt nicht erst der Eingang auf der Bank. Bei einem Einbehalt prüfe die Sperre.",
      "stripe" => "Prüfe, wann Stripe das Geld für dich erhalten hat. „Zahlung erfolgreich“ ist ein Hinweis. „Geldmittel verfügbar“ kann später sein.",
      "ebay" => "Prüfe den Zahlungseingang bei eBay in deinem Namen. Bestelldatum und Versandnachweis allein entscheiden nicht über das Jahr.",
      "github" => "Die Zusage zählt noch nicht. Prüfe, wann du oder ein Dienst in deinem Namen die Zahlung erhalten hat."
    }.fetch(provider)
  end
end
