# Be sure to restart your server when you modify this file.

# Configure parameters to be partially matched (e.g. passw matches password) and filtered from the log file.
# Use this to limit dissemination of sensitive information.
# See the ActiveSupport::ParameterFilter documentation for supported notations and behaviors.
Rails.application.config.filter_parameters += [
  :passw, :email, :secret, :token, :_key, :crypt, :salt, :certificate, :otp, :ssn, :cvv, :cvc,
  :invoice, :sales_document, :stripe_rows, :bookkeeping, :business_asset, :euer, :customer, :buyer, :seller,
  /\A(?:code|state)\z/,
  :iban, :bic, :address, :description, :details, :amount, :reference, :domain, :upload, :file, :query, :search
]
