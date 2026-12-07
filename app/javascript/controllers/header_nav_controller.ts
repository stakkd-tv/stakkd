import { Controller } from '@hotwired/stimulus'

// Keep each header navigation position across full-page Turbo Drive visits.
const positions = new Map<string, number>()

export default class extends Controller {
  static targets = ['row', 'previous', 'next']
  static values = { scrollKey: String }

  declare rowTarget: HTMLElement
  declare previousTarget: HTMLButtonElement
  declare nextTarget: HTMLButtonElement
  declare scrollKeyValue: string
  private observer?: ResizeObserver

  connect() {
    this.updateOverflow()
    const saved = positions.get(this.scrollKeyValue)
    if (saved !== undefined) this.rowTarget.scrollLeft = saved
    // Keep the saved position unless it hides the newly active section.
    const active = this.rowTarget.querySelector<HTMLElement>(
      '[data-active="true"]'
    )
    if (active) {
      const row = this.rowTarget.getBoundingClientRect()
      const tab = active.getBoundingClientRect()
      if (tab.left < row.left)
        this.rowTarget.scrollLeft += tab.left - row.left - 24
      else if (tab.right > row.right)
        this.rowTarget.scrollLeft += tab.right - row.right + 24
    }
    this.rowTarget.querySelectorAll<HTMLAnchorElement>('a').forEach((link) => {
      if (link.dataset.active === 'true')
        link.setAttribute('aria-current', 'page')
    })
    this.updateButtons()
    this.observer = new ResizeObserver(() => {
      this.updateOverflow()
      this.updateButtons()
    })
    this.observer.observe(this.element)
  }

  disconnect() {
    this.observer?.disconnect()
  }

  save() {
    // Desktop has no horizontal overflow; don't overwrite a saved position.
    if (this.rowTarget.scrollWidth > this.rowTarget.clientWidth) {
      positions.set(this.scrollKeyValue, this.rowTarget.scrollLeft)
    }
  }

  scroll() {
    this.save()
    this.updateButtons()
  }

  previous() {
    this.scrollBy(-1)
  }

  next() {
    this.scrollBy(1)
  }

  private scrollBy(direction: number) {
    this.rowTarget.scrollBy({
      left: direction * this.rowTarget.clientWidth * 0.75,
      behavior: window.matchMedia('(prefers-reduced-motion: reduce)').matches
        ? 'instant'
        : 'smooth'
    })
  }

  private updateOverflow() {
    // Measure with both arrows removed so they can't create their own overflow.
    const position = this.rowTarget.scrollLeft
    this.previousTarget.hidden = true
    this.nextTarget.hidden = true
    const overflowing = this.rowTarget.scrollWidth > this.rowTarget.clientWidth
    this.previousTarget.hidden = !overflowing
    this.nextTarget.hidden = !overflowing
    this.rowTarget.scrollLeft = position
  }

  private updateButtons() {
    this.previousTarget.disabled = this.rowTarget.scrollLeft <= 1
    this.nextTarget.disabled =
      this.rowTarget.scrollLeft + this.rowTarget.clientWidth >=
      this.rowTarget.scrollWidth - 1
  }
}
