import { play } from "sfx"

// Clippy's box (the black-tagged CLIPPY box, as in the shop): `say(text, { choices })` types his line out a
// letter at a time with a blip every other letter, and advance() (a click anywhere that isn't a control, see
// onboarding#advanceStory) finishes it, or once it's out, presses his "next" button if that's his only one. With choices (buttons under
// the line, there from the start), it resolves with the id of the one you press; without, once the line's out.
// Saying something new cuts off what he was saying (its promise resolves with null).
const LETTER_MS = 22

export class Story {
  constructor({ box, line, choices }) {
    Object.assign(this, { box, line, choices })
  }

  say(text, { choices = [], excited = false } = {}) {
    this.#cancel()
    this.text = text
    this.box.hidden = false
    this.box.toggleAttribute("data-excited", excited)
    return new Promise(resolve => {
      this.resolve = resolve
      this.#showChoices(choices)
      if (reducedMotion()) return this.#finish()
      let shown = 0
      this.line.textContent = ""
      this.timer = setInterval(() => {
        shown++
        this.line.textContent = text.slice(0, shown)
        if (shown % 2 === 0 && /\S/.test(text[shown - 1])) play(excited ? "blipHigh" : "blip")
        if (shown >= text.length) this.#finish()
      }, LETTER_MS)
    })
  }

  // Quiet: the box goes until he says something else.
  hush() {
    this.#cancel()
    this.box.hidden = true
  }

  disconnect() {
    this.#cancel()
  }

  // Moving the story on: the rest of the line if he's still typing, else his one way forward. A single choice is
  // one; with more, only one marked `advance` is (never a real decision like which idea).
  advance() {
    if (!this.resolve || this.box.hidden) return false
    if (this.timer != null) {
      this.#finish()
      return true
    }
    if (this.choices.hidden) return false
    const buttons = [ ...this.choices.querySelectorAll("button") ]
    const next = buttons.length === 1 ? buttons[0] : buttons.find(button => button.dataset.advance === "true")
    next?.click()
    return !!next
  }

  get talking() {
    return this.timer != null
  }

  // The line all at once. Without choices, that's him done.
  #finish() {
    if (!this.resolve) return
    clearInterval(this.timer)
    this.timer = null
    this.line.textContent = this.text
    if (this.choices.hidden) this.#settle(true)
  }

  // His choices go up with the line, so you can answer before he's finished saying it.
  #showChoices(choices) {
    this.choices.replaceChildren(...choices.map(({ id, label, primary, advance }) => {
      const button = document.createElement("button")
      button.type = "button"
      button.className = `clippy-box__choice${primary ? " clippy-box__choice--primary" : ""}`
      button.textContent = label
      button.dataset.choice = id
      if (advance) button.dataset.advance = "true"
      button.addEventListener("click", event => {
        event.stopPropagation()
        clearInterval(this.timer)
        this.timer = null
        this.line.textContent = this.text
        this.choices.hidden = true
        this.#settle(id)
      })
      return button
    }))
    this.choices.hidden = !choices.length
  }

  #settle(value) {
    const resolve = this.resolve
    this.resolve = null
    resolve?.(value)
  }

  #cancel() {
    clearInterval(this.timer)
    this.timer = null
    this.#settle(null)
  }
}

function reducedMotion() {
  return matchMedia("(prefers-reduced-motion: reduce)").matches
}
