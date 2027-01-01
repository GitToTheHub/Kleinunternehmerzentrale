# The only persisted credential is authenticated ciphertext on its own workspace.
class StripeConnection
  class Invalid < StandardError; end

  def initialize(workspace)
    @workspace = workspace
  end

  def connected? = @workspace&.stripe_key_ciphertext.present?
  def can_remember? = @workspace&.account? && @workspace.email_confirmed?

  def remember!(key)
    raise Invalid unless can_remember? && key.start_with?("rk_live_")

    store!(key, previous: nil)
  end

  def connect!(credentials)
    raise Invalid unless can_remember?

    store!(credentials, previous: nil)
  end

  def oauth?
    connected? && decrypt.is_a?(Hash)
  rescue Invalid
    false
  end

  def read
    raise Invalid unless connected? && can_remember?

    credentials = decrypt
    return credentials if credentials.is_a?(String)

    if credentials.fetch("expires_at") <= Time.current.to_i
      previous = @workspace.stripe_key_ciphertext
      credentials = StripeOauth.refresh(credentials)
      store!(credentials, previous: previous)
    end
    StripeOauth::AccessToken.new(credentials.fetch("access_token"))
  end

  def disconnect!
    @workspace.update!(stripe_key_ciphertext: nil) if connected?
  end

  private

  def decrypt
    encryptor.decrypt_and_verify(@workspace.stripe_key_ciphertext, purpose: purpose) || raise(Invalid)
  rescue ActiveSupport::MessageEncryptor::InvalidMessage
    raise Invalid
  end

  # Never undo a disconnect or overwrite a newer connection during a network call.
  def store!(value, previous:)
    ciphertext = encryptor.encrypt_and_sign(value, purpose: purpose)
    @workspace.with_lock do
      raise Invalid unless can_remember? && @workspace.stripe_key_ciphertext == previous

      @workspace.update!(stripe_key_ciphertext: ciphertext)
    end
  end

  def purpose = "stripe:workspace:#{@workspace.id}"

  def encryptor
    key = Rails.application.key_generator.generate_key("stripe-restricted-key-v1", 32)
    ActiveSupport::MessageEncryptor.new(key, cipher: "aes-256-gcm", serializer: JSON)
  end
end
