// The site (ADR 0002): Turbo Drive on every link and form, Stimulus for the
// few places that need a script of their own (app/javascript/controllers).
import "@hotwired/turbo-rails"
import "controllers"

// A screen that is still the app's web build (/app/..., SiteNav) is a page
// of its own, not one for Turbo to swap into this one: let the browser load it.
document.addEventListener("turbo:click", (event) => {
  if (new URL(event.detail.url, window.location.href).pathname.startsWith("/app")) event.preventDefault()
})
