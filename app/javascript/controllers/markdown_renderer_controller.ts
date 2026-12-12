import { Controller } from '@hotwired/stimulus'
import { renderMarkdown } from '../helpers/render_markdown'

// Connects to data-controller="markdown-renderer"
export default class extends Controller {
  static values = { markdown: String }

  declare markdownValue: string

  connect() {
    this.element.innerHTML = renderMarkdown(this.markdownValue)
  }
}
