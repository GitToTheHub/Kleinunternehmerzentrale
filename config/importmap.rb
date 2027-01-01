# Pin npm packages by running ./bin/importmap

pin "application"
pin "keyboard_navigation", to: "keyboard_navigation.js"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin "pagedjs", to: "paged.esm.js", preload: false # @0.4.3
pin "pdfjs-dist", to: "pdfjs.js", preload: false # @6.5.438
pin "e_invoice", to: "e_invoice.js", preload: false
pin_all_from "app/javascript/controllers", under: "controllers"
pin "expense_search", to: "expense_search.js"
pin "price_input", to: "price_input.js"
pin "trix", to: "trix.js"
pin "@rails/actiontext", to: "actiontext.esm.js"
pin "dialog_focus", to: "dialog_focus.js"
pin "dialog_scroll_lock", to: "dialog_scroll_lock.js"
pin "scroll_to_context", to: "scroll_to_context.js"
pin "confirm_dialog", to: "confirm_dialog.js"
pin "unsaved_changes", to: "unsaved_changes.js"
pin "suggestion_navigation", to: "suggestion_navigation.js"
pin "dialog_frame", to: "dialog_frame.js"
pin "form_validation", to: "form_validation.js"
pin "stripe_report", to: "stripe_report.js", preload: false
