import { Controller } from '@hotwired/stimulus'
import { csrfToken } from '../helpers/csrfToken'

interface ReactionSummary {
  counts: Record<string, number>
  selection: string | null
}

export default class extends Controller {
  static targets = ['trigger', 'picker', 'choice', 'count', 'status']
  static values = { url: String }

  declare readonly triggerTarget: HTMLButtonElement
  declare readonly pickerTarget: HTMLElement
  declare readonly choiceTargets: HTMLButtonElement[]
  declare readonly countTargets: HTMLElement[]
  declare readonly statusTarget: HTMLElement
  declare readonly urlValue: string

  private pending = false

  opened() {
    if (!this.pickerTarget.matches(':popover-open')) return

    this.position()
    const selected = this.choiceTargets.find(
      (choice) => choice.getAttribute('aria-pressed') === 'true'
    )
    const initialChoice = selected ?? this.choiceTargets[0]
    initialChoice?.focus()
  }

  position() {
    const picker = this.pickerTarget
    if (!picker.matches(':popover-open')) return

    const trigger = this.triggerTarget.getBoundingClientRect()
    const { width, height } = picker.getBoundingClientRect()
    const gap = 6
    const edge = 8
    const below = trigger.bottom + gap
    const above = trigger.top - height - gap
    const top = below + height <= window.innerHeight - edge ? below : above

    picker.style.left = `${Math.max(edge, Math.min(trigger.right - width, window.innerWidth - width - edge))}px`
    picker.style.top = `${Math.max(edge, top)}px`
  }

  async choose(event: Event) {
    if (this.pending) return

    const choice = event.currentTarget as HTMLButtonElement
    const clearing = choice.getAttribute('aria-pressed') === 'true'
    this.pending = true
    this.statusTarget.textContent = ''
    this.pickerTarget.setAttribute('aria-busy', 'true')

    try {
      const response = await fetch(this.urlValue, {
        method: clearing ? 'DELETE' : 'PUT',
        headers: {
          Accept: 'application/json',
          'Content-Type': 'application/json',
          'X-CSRF-Token': csrfToken()
        },
        body: clearing
          ? undefined
          : JSON.stringify({ kind: choice.dataset.reactionKind })
      })
      if (!response.ok) throw new Error('Reaction request failed')

      this.renderSummary((await response.json()) as ReactionSummary)
      if (this.pickerTarget.matches(':popover-open')) {
        this.pickerTarget.hidePopover()
        this.triggerTarget.focus()
      }
    } catch {
      this.statusTarget.textContent =
        'Could not update your reaction. Try again.'
    } finally {
      this.pending = false
      this.pickerTarget.removeAttribute('aria-busy')
    }
  }

  private renderSummary({ counts, selection }: ReactionSummary) {
    for (const choice of this.choiceTargets) {
      const kind = choice.dataset.reactionKind ?? ''
      choice.setAttribute('aria-pressed', String(selection === kind))
      const quantity = choice.querySelector('[data-reaction-count]')
      if (quantity) quantity.textContent = String(counts[kind] ?? 0)
    }

    for (const chip of this.countTargets) {
      const kind = chip.dataset.reactionKind ?? ''
      const count = counts[kind] ?? 0
      chip.hidden = count === 0
      chip.dataset.selected = String(selection === kind)
      const quantity = chip.querySelector('[data-reaction-count]')
      if (quantity) quantity.textContent = String(count)
    }
  }
}
