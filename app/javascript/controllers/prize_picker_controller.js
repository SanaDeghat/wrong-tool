import { Controller } from "@hotwired/stimulus"

const INTERVAL = 3200
const FIRST_DWELL = 3 // the smallest prize, where most start, stays up three times as long
const RESUME_AFTER = 15000

// The hero's prize shelf. It walks along the prizes by itself, resting longest on the first; picking one (or ‹ ›) holds it there for a while, and
// so does a pointer or focus resting on the shelf. Holds still for reduced motion. The stylesheet does the showing:
// aria-pressed on the prize, .is-picked on its card, and --picked for how far the track fills.
export default class extends Controller {
  static targets = [ "prize", "detail", "shelf", "card" ]

  connect() {
    this.index = 0
    if (matchMedia("(prefers-reduced-motion: reduce)").matches) return

    this.#schedule()
  }

  disconnect() {
    clearTimeout(this.timer)
    clearTimeout(this.resume)
  }

  choose(event) {
    this.#pick(this.prizeTargets.indexOf(event.currentTarget))
  }

  previous() {
    this.#pick(this.index - 1)
  }

  next() {
    this.#pick(this.index + 1)
  }

  hold() {
    this.held = true
  }

  release() {
    this.held = false
  }

  #schedule() {
    this.timer = setTimeout(() => this.#tick(), this.index === 0 ? INTERVAL * FIRST_DWELL : INTERVAL)
  }

  #tick() {
    if (!(this.held || this.paused || this.element.closest("[hidden]"))) this.#show(this.index + 1)
    this.#schedule()
  }

  // Someone picked: stay on it, and say what it needs to anyone listening.
  #pick(index) {
    this.paused = true
    clearTimeout(this.resume)
    this.resume = setTimeout(() => { this.paused = false }, RESUME_AFTER)
    this.cardTarget.setAttribute("aria-live", "polite")
    this.#show(index)
  }

  #show(index) {
    const count = this.prizeTargets.length
    this.index = (index + count) % count
    this.element.style.setProperty("--picked", this.index)

    this.prizeTargets.forEach((prize, i) => prize.setAttribute("aria-pressed", i === this.index))
    this.detailTargets.forEach((detail, i) => {
      detail.classList.toggle("is-picked", i === this.index)
      if (i === this.index) detail.removeAttribute("aria-hidden")
      else detail.setAttribute("aria-hidden", "true")
    })

    const prize = this.prizeTargets[this.index]
    // On phones the shelf scrolls sideways: keep the picked one in the middle, without moving the page.
    const shelf = this.shelfTarget
    if (shelf.scrollWidth > shelf.clientWidth) {
      shelf.scrollTo({ left: prize.offsetLeft - (shelf.clientWidth - prize.offsetWidth) / 2, behavior: "smooth" })
    }
    this.shelfTarget.dataset.formula = `=PRIZE("${prize.dataset.name}")`
    this.cardTarget.dataset.formula = `=NEEDS("${this.detailTargets[this.index].dataset.goal}")`
    this.dispatch("change") // so the formula bar keeps up
  }
}
