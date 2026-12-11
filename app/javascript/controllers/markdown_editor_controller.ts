import { Controller } from '@hotwired/stimulus'
import EasyMDE from 'easymde'
import { MARKED_CONFIG } from '../helpers/marked'
import { sanitize } from '../helpers/sanitize_html'
import {
  spoilerToolbarButton,
  trackSpoilerToolbarState
} from '../helpers/spoiler_toolbar'

const compactToolbar = [
  'bold',
  'italic',
  spoilerToolbarButton,
  '|',
  'quote',
  'unordered-list',
  'ordered-list',
  '|',
  'link',
  'preview'
] as const

const fullToolbar = [
  'bold',
  'italic',
  spoilerToolbarButton,
  'heading',
  '|',
  'quote',
  'unordered-list',
  'ordered-list',
  'check-list',
  '|',
  'link',
  'image',
  '|',
  'preview',
  '|',
  'guide'
] as const

// Connects to data-controller="markdown-editor" on a textarea.
export default class extends Controller<HTMLTextAreaElement> {
  static values = { compact: Boolean }

  declare readonly compactValue: boolean
  private editor?: EasyMDE

  connect() {
    this.editor = new EasyMDE({
      element: this.element,
      toolbar: [...(this.compactValue ? compactToolbar : fullToolbar)],
      ...(this.compactValue && {
        minHeight: '5rem',
        forceSync: true
      }),
      spellChecker: false,
      previewClass: 'rendered-markdown',
      renderingConfig: {
        sanitizerFunction: sanitize,
        markedOptions: MARKED_CONFIG
      }
    })

    const input = this.editor.codemirror.getInputField()
    for (const name of ['aria-label', 'aria-describedby', 'aria-invalid']) {
      const value = this.element.getAttribute(name)
      if (value !== null) input.setAttribute(name, value)
    }
    trackSpoilerToolbarState(this.editor)
  }

  disconnect() {
    this.editor?.toTextArea()
    this.editor = undefined
  }
}
