import { Controller } from "@hotwired/stimulus"

// Starting another game, on onboarding's sheet: picking a platform tile folds A1 into its cell (tap it to pick again)
// and opens A2, the game. Under Other, A2 asks which tool too.
export default class extends Controller {
  static targets = [ "platformRow", "gameRow", "summary", "value", "idea" ]

  pick({ target }) {
    this.valueTarget.textContent = target.dataset.name
    this.summaryTarget.disabled = false
    this.platformRowTarget.dataset.state = "done"
    this.gameRowTarget.dataset.state = "active"
    this.#step(2)
    const focus = target.value === "other" ? this.element.querySelector(".new-game__other input") : this.ideaTarget
    requestAnimationFrame(() => focus.focus())
  }

  reopen() {
    this.platformRowTarget.dataset.state = "active"
    this.gameRowTarget.dataset.state = "locked"
    this.#step(1)
    this.platformRowTarget.querySelector("input:checked, input")?.focus()
  }

  #step(number) {
    const progress = this.element.querySelector(".app-bar__progress")
    if (progress) progress.textContent = `Step ${number} of 2`
    const name = this.element.querySelector(".formula-bar__name")
    if (name) name.textContent = `A${number}`
  }
}
