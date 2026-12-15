# The site's JavaScript (ADR 0002): Turbo and Stimulus from their gems, and our
# Stimulus controllers, served by Propshaft through an import map. No Node.
pin "application"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"
