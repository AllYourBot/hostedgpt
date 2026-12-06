import { Controller } from "@hotwired/stimulus"

// The row lives inside a sortable item: the sortable ghost clone strips Stimulus wiring
// from its scenery copy only, so the row's own controller stays connected through drags
// and morphs like any other row controller.

const reactionStates = new Map()

export default class extends Controller {
  static targets = ["button", "panel", "chips", "chipTemplate"]
  static values = { reactUrl: String, unreactUrl: String, unreactLabel: String }

  connect() {
    this.#state.controller = this
    for (const record of this.#state.emojis.values()) {
      this.#apply(record.emoji, record.desired)
    }
  }

  disconnect() {
    if (this.#state.controller === this) this.#state.controller = null
  }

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
    const record = this.#recordFor(emoji, button.dataset.reacted === "true")
    const reacted = !record.desired
    record.desired = reacted
    record.version += 1

    // The chip flips optimistically for instant feel; a non-2xx answer or a failed fetch
    // reverts it, since 204 endpoints never re-render and a stuck chip would lie until the
    // next full render of this row.
    this.#apply(emoji, reacted)
    this.#enqueue(emoji, reacted, record.version, record)

    this.#closeAndFocus()
  }

  reconcile(emoji, reacted) {
    this.#apply(emoji, reacted)
  }

  navigate(event) {
    if (this.panelTarget.classList.contains("hidden")) return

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

  #recordFor(emoji, reacted) {
    const state = this.#state
    let record = state.emojis.get(emoji)
    if (!record) {
      record = { emoji, committed: reacted, desired: reacted, version: 0, chain: Promise.resolve() }
      state.emojis.set(emoji, record)
    }
    return record
  }

  #enqueue(emoji, reacted, version, record) {
    record.chain = record.chain.then(async () => {
      const body = new FormData()
      body.append("emoji", emoji)

      try {
        const response = await fetch(reacted ? this.reactUrlValue : this.unreactUrlValue, {
          method: "POST",
          body,
          headers: { "X-CSRF-Token": this.#csrfToken },
        })

        if (!response.ok) throw new Error("reaction request failed")
        record.committed = reacted
      } catch {
        if (version !== record.version) return

        record.desired = record.committed
        this.#applyToCurrent(emoji, record.desired)
      }
    })
  }

  #applyToCurrent(emoji, reacted) {
    const controller = this.#state.controller
    if (controller) {
      controller.reconcile(emoji, reacted)
    } else {
      this.#apply(emoji, reacted)
    }
  }

  get #state() {
    let state = reactionStates.get(this.element.id)
    if (!state) {
      state = { controller: null, emojis: new Map() }
      reactionStates.set(this.element.id, state)
    }
    return state
  }

  #addChip(emoji) {
    const chip = this.chipTemplateTarget.content.firstElementChild.cloneNode(true)
    chip.dataset.emoji = emoji
    chip.dataset.emojiChip = emoji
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
