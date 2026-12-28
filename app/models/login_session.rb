class LoginSession < ApplicationRecord
  belongs_to :workspace
  scope :active, -> { where(expires_at: Time.current...) }
  scope :expired, -> { where(expires_at: ...Time.current) }

  def self.browser_name(agent)
    case agent.to_s
    when /Edg(e|A|iOS)?\// then "Edge"
    when /Firefox|FxiOS/ then "Firefox"
    when /Chrome|CriOS/ then "Chrome"
    when /Safari/ then "Safari"
    else "Browser"
    end
  end

  def self.issue!(workspace, agent)
    token = SecureRandom.hex(32)
    login = workspace.login_sessions.create!(token_digest: Digest::SHA256.hexdigest(token),
      browser: browser_name(agent), last_seen_at: Time.current, rotated_at: Time.current, expires_at: 30.days.from_now)
    [ login, token ]
  end

  def self.lookup(token)
    active.find_by(token_digest: Digest::SHA256.hexdigest(token))
  end

  def record_activity
    if rotated_at < 7.days.ago
      token = SecureRandom.hex(32)
      # Bei parallelen Tabs darf nur der erste Aufruf den Schlüssel austauschen.
      changed = self.class.active.where(id: id, token_digest: token_digest).update_all(
        token_digest: Digest::SHA256.hexdigest(token), rotated_at: Time.current, last_seen_at: Time.current)
      yield token if changed == 1
    elsif last_seen_at < 15.minutes.ago
      update_column(:last_seen_at, Time.current)
    end
  end
end
