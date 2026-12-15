import { Controller } from "@hotwired/stimulus"

// The holiday layer's Snow button: turns the snowfall off (or back on), and remembers it for a year in a cookie,
// so the page comes back the way you left it without a flash of snow.
export default class extends Controller {
  toggleSnow(event) {
    const off = this.element.classList.toggle("holiday--no-snow")
    event.currentTarget.setAttribute("aria-pressed", String(!off))
    document.cookie = `snow=${off ? "off" : "on"}; path=/; max-age=31536000; samesite=lax`
  }
}
