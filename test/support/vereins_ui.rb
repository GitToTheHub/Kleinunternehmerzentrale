module VereinsUi
  def wait_for_page_controllers
    assert_selector "html", wait: 10 do |root|
      root.evaluate_script(<<~JS)
        (() => {
          const elements = [...document.querySelectorAll('[data-controller]')];
          return elements.every(element => element.dataset.controller.split(/\\s+/).filter(Boolean).every(identifier =>
            window.Stimulus?.getControllerForElementAndIdentifier(element, identifier)
          ));
        })()
      JS
    end
  end

  def each_layout
    [ [ 1440, 1000 ], [ 390, 844 ] ].each do |width, height|
      page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: height, deviceScaleFactor: 1, mobile: width < 600)
      %w[light dark].each do |scheme|
        page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-color-scheme", value: scheme } ])
        yield width, scheme
      end
    end
  end

  def simulate_insets
    execute_script <<~JS
      const root = document.documentElement;
      for (const [side, value] of Object.entries({top: 24, right: 32, bottom: 34, left: 44})) {
        root.style.setProperty('--safe-' + side, value + 'px');
      }
    JS
  end

  def assert_safe_bounds(element, vertical: true)
    bounds = execute_script(<<~JS, element)
      const rect = arguments[0].getBoundingClientRect();
      return {left: rect.left, right: innerWidth - rect.right, top: rect.top, bottom: innerHeight - rect.bottom};
    JS
    assert_operator bounds["left"], :>=, 44
    assert_operator bounds["right"], :>=, 32
    if vertical
      assert_operator bounds["top"], :>=, 24
      assert_operator bounds["bottom"], :>=, 34
    end
  end
end
