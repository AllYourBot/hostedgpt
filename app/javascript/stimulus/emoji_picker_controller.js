import { Controller } from "@hotwired/stimulus"

// Opens a small emoji panel for a conversation row and posts the chosen emoji without
// navigating. Selected emojis render as chips beside the trigger; each chip is itself a
// toggle that removes that reaction. The panel offers the emojis the user has not selected.
//
// The row lives inside a sortable item: the sortable ghost clone strips Stimulus wiring
// from its scenery copy only, so the row's own controller stays connected through drags
// and morphs like any other row controller. The trigger stops propagation so the
// document-level close does not shut the panel in the same click that opened it.

export default class extends Controller {
  static targets = ["button", "panel", "chips"]
  static values = { reactUrl: String, unreactUrl: String, unreactLabel: String }

  toggle(event) {
    event.stopPropagation() // the document-level close must not shut the panel this click opened
    this.#closeOthers()

    const hidden = this.panelTarget.classList.toggle("hidden")
    this.buttonTarget.setAttribute("aria-expanded", String(!hidden))
    if (!hidden) this.#focusFirstEmoji()
  }

  close() {
    if (this.panelTarget.classList.contains("hidden")) return

    this.panelTarget.classList.add("hidden")
    this.buttonTarget.setAttribute("aria-expanded", "false")
  }

  select(event) {
    event.stopPropagation() // the panel hides itself; the document-level close stays out of it
    const button = event.currentTarget
    const emoji = button.dataset.emoji
    const reacted = button.dataset.reacted === "true"

    // The chip flips optimistically for instant feel; a non-2xx answer or a failed fetch
    // reverts it, since 204 endpoints never re-render and a stuck chip would lie until the
    // next full render of this row.
    this.#apply(emoji, !reacted)

    const body = new FormData()
    body.append("emoji", emoji)

    fetch(reacted ? this.unreactUrlValue : this.reactUrlValue, {
      method: "POST",
      body,
      headers: { "X-CSRF-Token": this.#csrfToken },
    }).then((response) => {
      if (!response.ok) this.#apply(emoji, reacted)
    }).catch(() => this.#apply(emoji, reacted))

    this.#closeAndFocus()
  }

  navigate(event) {
    if (event.key === "Escape") {
      event.preventDefault()
      this.#closeAndFocus()
      return
    }

    const keys = ["ArrowRight", "ArrowLeft", "ArrowDown", "ArrowUp", "Home", "End"]
    if (!keys.includes(event.key)) return

    event.preventDefault()
    const buttons = this.#visibleEmojiButtons()
    if (buttons.length === 0) return

    const current = buttons.indexOf(document.activeElement)
    const last = buttons.length - 1
    let next = current

    switch (event.key) {
      case "Home": next = 0; break
      case "End": next = last; break
      case "ArrowRight":
      case "ArrowDown": next = current >= last ? 0 : current + 1; break
      case "ArrowLeft":
      case "ArrowUp": next = current <= 0 ? last : current - 1; break
    }

    buttons[next].focus()
  }

  #apply(emoji, reacted) {
    const panelButton = this.panelTarget.querySelector(`[data-emoji="${emoji}"]`)
    if (panelButton) {
      panelButton.dataset.reacted = String(reacted)
      panelButton.classList.toggle("hidden", reacted)
    }

    const chip = this.chipsTarget.querySelector(`[data-emoji-chip="${emoji}"]`)
    if (reacted) {
      if (!chip) this.#addChip(emoji)
    } else if (chip) {
      chip.remove()
    }
  }

  #addChip(emoji) {
    const chip = document.createElement("button")
    chip.type = "button"
    chip.dataset.action = "click->emoji-picker#select"
    chip.dataset.emoji = emoji
    chip.dataset.reacted = "true"
    chip.dataset.emojiChip = emoji
    chip.dataset.role = "react-chip-conversation"
    chip.className = "cursor-pointer rounded px-0.5 text-sm leading-none hover:scale-125"
    chip.textContent = emoji
    chip.setAttribute("aria-label", `${emoji} ${this.unreactLabelValue}`)
    this.chipsTarget.append(chip)
  }

  #visibleEmojiButtons() {
    return Array.from(this.panelTarget.querySelectorAll("[data-emoji]"))
      .filter((button) => !button.classList.contains("hidden"))
  }

  #focusFirstEmoji() {
    this.#visibleEmojiButtons()[0]?.focus()
  }

  #closeAndFocus() {
    this.close()
    this.buttonTarget.focus()
  }

  #closeOthers() {
    for (const root of document.querySelectorAll('[data-controller="emoji-picker"]')) {
      if (root === this.element) continue
      this.application.getControllerForElementAndIdentifier(root, "emoji-picker")?.close()
    }
  }

  get #csrfToken() {
    return document.querySelector('meta[name="csrf-token"]')?.content
  }
}
