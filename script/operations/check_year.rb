# Im letzten Quartal auch auf den nächsten Jahreswechsel vorbereiten.
today = Date.current
year = today.month >= 10 ? today.year + 1 : today.year
missing = []
missing << "amtliche EÜR-Felder" unless EuerFields.supported?(year)
missing << "geprüfte Berechnungsregeln" unless EuerTaxRules.checked?(year)
missing << "jährliche Informationswerte" unless Steuerwerte::STAND.include?(year.to_s)

if missing.any?
  message = "Für #{year} prüfen: #{missing.join(', ')}. Vorgehen in docs/euer-jahreswechsel.md."
  abort(ENV["GITHUB_ACTIONS"] == "true" ? "::error title=Steuerjahr #{year} noch nicht geprüft::#{message}" : message)
end
puts "Jahresstände für #{year} hinterlegt. Die fachliche Prüfung erfolgt anhand der amtlichen Quellen."
