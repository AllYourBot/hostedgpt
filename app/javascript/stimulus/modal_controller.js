import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "dialog" ]
  static outlets = [ "image-loader" ]
  static values = { openOnConnect: Boolean }

  connect() {
    if (this.openOnConnectValue) this.open()
  }

  open() {
    this.#dialog.showModal()
    this.imageLoaderOutlets.forEach(loader => loader.load())
  }

  close() {
    this.#dialog.close()
  }

  keydownQuestionOpen(event) {
    if (event.key != '?' || !event.shiftKey || ["INPUT", "TEXTAREA"].includes(event.target.tagName)) return
    this.open()
  }

  get #dialog() {
    return this.hasDialogTarget ? this.dialogTarget : this.element
  }
}
