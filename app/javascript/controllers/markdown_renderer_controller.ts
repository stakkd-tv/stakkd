import { Controller } from '@hotwired/stimulus'
import { Marked } from 'marked'
import { MARKED_CONFIG } from '../helpers/marked'
import { sanitize } from '../helpers/sanitize_html'

const markdownParser = new Marked({
  ...MARKED_CONFIG,
  gfm: true,
  breaks: false
})

// Connects to data-controller="markdown-renderer"
export default class extends Controller {
  static values = { markdown: String }

  declare markdownValue: string

  connect() {
    const html = markdownParser.parse(this.markdownValue, { async: false })
    this.element.innerHTML = sanitize(html)
  }
}
