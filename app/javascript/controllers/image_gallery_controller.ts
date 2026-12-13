import { Controller } from '@hotwired/stimulus'
import { csrfToken } from '../helpers/csrfToken'

interface ImageVotes {
  counts: Record<string, number>
  selection: string | null
}

export default class extends Controller<HTMLElement> {
  async vote(event: Event) {
    const button = event.currentTarget as HTMLButtonElement
    const card = button.closest<HTMLElement>('[data-image-attachment-id]')
    const status = card?.querySelector('[data-image-vote-status]')
    const url = button.dataset.imageVoteUrl
    const kind = button.dataset.imageVote
    if (
      !card ||
      !status ||
      !url ||
      !kind ||
      card.getAttribute('aria-busy') === 'true'
    ) {
      return
    }

    card.setAttribute('aria-busy', 'true')
    status.textContent = ''

    try {
      const clearing = button.getAttribute('aria-pressed') === 'true'
      const response = await fetch(url, {
        method: clearing ? 'DELETE' : 'PUT',
        headers: {
          Accept: 'application/json',
          'Content-Type': 'application/json',
          'X-CSRF-Token': csrfToken()
        },
        body: clearing ? undefined : JSON.stringify({ kind })
      })
      if (!response.ok) throw new Error('Image vote request failed')

      this.applyVotes(card, (await response.json()) as ImageVotes)
    } catch {
      status.textContent = 'Could not update your vote. Try again.'
    } finally {
      card.removeAttribute('aria-busy')
    }
  }

  private applyVotes(card: HTMLElement, { counts, selection }: ImageVotes) {
    for (const button of card.querySelectorAll<HTMLElement>(
      '[data-image-vote]'
    )) {
      const kind = button.dataset.imageVote ?? ''
      button.setAttribute('aria-pressed', String(selection === kind))
      const count = button.querySelector('[data-image-vote-count]')
      if (count) count.textContent = String(counts[kind] ?? 0)
    }
  }
}
