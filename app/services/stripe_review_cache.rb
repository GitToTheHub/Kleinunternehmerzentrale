class StripeReviewCache
  LIFETIME = 30.minutes

  def initialize(workspace, scope)
    @scope = "stripe-review:#{workspace.id}:#{scope}"
    @store = Rails.configuration.x.stripe_review.cache || Rails.cache
  end

  def write(rows)
    id = SecureRandom.hex(16)
    encrypted = encryptor.encrypt_and_sign(rows, purpose: "#{@scope}:#{id}", expires_in: LIFETIME)
    id if @store.write("stripe-review:#{id}", encrypted, expires_in: LIFETIME)
  end

  def read(id)
    return unless id.is_a?(String) && id.match?(/\A[0-9a-f]{32}\z/)

    encrypted = @store.read("stripe-review:#{id}")
    encryptor.decrypt_and_verify(encrypted, purpose: "#{@scope}:#{id}") if encrypted
  rescue ActiveSupport::MessageEncryptor::InvalidMessage
    nil
  end

  def live_request(from:, to:, initial: nil)
    encryptor.encrypt_and_sign([ from, to, initial ], purpose: "#{@scope}:live")
  end

  def live_params(token)
    encryptor.decrypt_and_verify(token, purpose: "#{@scope}:live") if token.is_a?(String)
  rescue ActiveSupport::MessageEncryptor::InvalidMessage
    nil
  end

  def take_initial(id)
    rows = read(id)
    @store.delete("stripe-review:#{id}") if rows
    rows
  end

  private

  def encryptor
    key = Rails.application.key_generator.generate_key("stripe-review-v1", 32)
    ActiveSupport::MessageEncryptor.new(key, cipher: "aes-256-gcm", serializer: JSON)
  end
end
