import { Controller } from "@hotwired/stimulus"

// Selects the browser's time zone in a time zone <select>. The names value maps the IANA
// name the browser reports to the option value to pick; a zone with no entry is left as is.
export default class extends Controller {
  static values = { names: Object }

  connect() {
    const name = this.namesValue[Intl.DateTimeFormat().resolvedOptions().timeZone]
    if (name) this.element.value = name
  }
}
