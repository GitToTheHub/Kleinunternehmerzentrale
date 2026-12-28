require "test_helper"

class LoginSessionsTest < ActionDispatch::IntegrationTest
  setup do
    @credentials = { email: "konto@example.test", password: "passwort-12345" }
    @account = Workspace.create!(@credentials)
  end

  test "Geräte werden einzeln angemeldet und unabhängig widerrufen" do
    post session_url, params: @credentials
    first = cookies[:workspace]
    other = open_session
    other.post session_url, params: @credentials
    assert_equal 2, @account.login_sessions.count
    get session_url
    assert_select "main section", 2
    assert_select "h2", text: /Dieses Gerät/, count: 1
    assert_includes response.headers["Cache-Control"], "no-store"
    delete others_session_url
    other.get session_url
    assert_equal 302, other.response.status
    assert_no_difference "Workspace.count" do
      other.post bookkeeping_entries_url, params: { bookkeeping_entry: { paid_on: "2026-10-12", kind: "income", description: "Test", amount: "20" } }
      assert_equal 303, other.response.status
    end
    get session_url
    assert_response :success
    delete session_url
    assert_empty @account.login_sessions.reload
    cookies[:workspace] = first
    get session_url
    assert_redirected_to new_session_url
  end

  test "Anmeldung wechselt ihren Schlüssel und endet nach 30 Tagen" do
    post session_url, params: @credentials
    key = cookies[:workspace]
    travel 8.days do
      get session_url
      assert_response :success
      assert_not_equal key, cookies[:workspace]
      other = open_session
      other.cookies[:workspace] = key
      other.get session_url
      assert_equal 302, other.response.status
    end
    travel 31.days do
      get session_url
      assert_redirected_to new_session_url
      PurgeInactiveWorkspacesJob.perform_now
      assert_empty @account.login_sessions
    end
  end

  test "Passwortwechsel widerruft andere Anmeldungen und der Export enthält keine Schlüssel" do
    other = open_session
    other.post session_url, params: @credentials
    patch password_reset_url(@account.generate_token_for(:password_reset)), params: { password: "neues-passwort", password_confirmation: "neues-passwort" }
    assert_equal 1, @account.login_sessions.count
    other.get session_url
    assert_equal 302, other.response.status
    get export_url
    Zip::File.open_buffer(response.body) do |zip|
      info = JSON.parse(zip.read("anmeldungen.json")).sole
      assert_equal %w[browser created_at expires_at last_seen_at], info.keys.sort
    end
    delete account_url, params: { password: "neues-passwort" }
    assert_not LoginSession.exists?(workspace_id: @account.id)
  end

  test "Passwort muss bestätigt und darf nicht still abgeschnitten werden" do
    [ [ "a" * 73, "a" * 73 ], [ "mein-passwort", "mein-passwort2" ] ].each do |password, confirmation|
      post account_url, params: { email: "anderes@example.test", password: password, password_confirmation: confirmation }
      assert_response :unprocessable_entity
      assert_not Workspace.exists?(email: "anderes@example.test")
    end
  end

  test "ein kopiertes Gast-Cookie gilt nach der Registrierung nicht mehr" do
    post bookkeeping_entries_url, params: { bookkeeping_entry: { paid_on: "2026-10-12", kind: "income", description: "Test", amount: "20" } }
    guest = open_session
    guest.cookies[:workspace] = cookies[:workspace]
    post account_url, params: { email: "eigen@example.test", password: "passwort-12345", password_confirmation: "passwort-12345" }
    guest.get export_path
    assert_equal 302, guest.response.status
    get session_path
    assert_response :success
  end

  test "leere E-Mail erzeugt weder Konto noch Nachricht an einen Gast" do
    post account_url, params: @credentials.merge(email: " ", password_confirmation: @credentials[:password])
    assert_response :unprocessable_entity
    assert_no_enqueued_emails { post password_resets_url, params: { email: "" } }
    assert_empty LoginSession.all
  end
end
