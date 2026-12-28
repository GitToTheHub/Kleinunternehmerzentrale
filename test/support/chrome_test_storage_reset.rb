module ChromeTestStorageReset
  attr_accessor :test_origin

  private

  def execute_cdp(command, params = {})
    return super unless command == "Storage.clearDataForOrigin" && params[:origin] == "*"

    super("Network.clearBrowserCookies", {})
    super("Network.clearBrowserCache", {})
    super(command, origin: test_origin, storageTypes: "all")
    old_tab = browser.window_handle
    browser.switch_to.new_window(:tab)
    new_tab = browser.window_handle
    browser.switch_to.window(old_tab)
    browser.close
    browser.switch_to.window(new_tab)
  end
end
