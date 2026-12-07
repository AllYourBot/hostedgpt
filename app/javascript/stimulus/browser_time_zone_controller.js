import { Controller } from "@hotwired/stimulus"

// namesValue maps the browser's IANA zone name to the <option> value to select.
export default class extends Controller {
  static values = { names: Object }

  connect() {
    const name = this.namesValue[Intl.DateTimeFormat().resolvedOptions().timeZone]
    if (name) this.element.value = name
  }
}
