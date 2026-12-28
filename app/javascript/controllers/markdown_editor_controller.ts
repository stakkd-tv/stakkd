import { Controller } from '@hotwired/stimulus'
import EasyMDE from 'easymde'
import { renderMarkdown } from '../helpers/render_markdown'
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

const toolbarIcons = {
  bold: 'ph-fill ph-text-b',
  italic: 'ph-fill ph-text-italic',
  heading: 'ph-fill ph-text-h',
  quote: 'ph-fill ph-quotes',
  'unordered-list': 'ph-fill ph-list-bullets',
  'ordered-list': 'ph-fill ph-list-numbers',
  'check-list': 'ph ph-check-square',
  link: 'ph-fill ph-link',
  image: 'ph-fill ph-image',
  preview: 'ph-fill ph-eye',
  guide: 'ph-fill ph-question'
}

// EasyMDE 2.21 builds its buttons before applying the iconClassMap option.
// Replace only the icons so the built-in actions and shortcuts stay intact.
function applyToolbarIcons(editor: EasyMDE) {
  const toolbar = editor.codemirror
    .getWrapperElement()
    .parentElement?.querySelector('.editor-toolbar')
  if (!toolbar) return

  for (const [tool, classes] of Object.entries(toolbarIcons)) {
    const icon = toolbar.querySelector(`button.${tool} > i`)
    if (!icon) continue
    icon.className = classes
    icon.setAttribute('aria-hidden', 'true')
  }
}

// Connects to data-controller="markdown-editor" on a textarea.
export default class extends Controller<HTMLTextAreaElement> {
  static values = { compact: Boolean }

  declare readonly compactValue: boolean
  private editor?: EasyMDE

  connect() {
    this.editor = new EasyMDE({
      element: this.element,
      autoDownloadFontAwesome: false,
      toolbar: [...(this.compactValue ? compactToolbar : fullToolbar)],
      ...(this.compactValue && {
        minHeight: '5rem',
        forceSync: true
      }),
      spellChecker: false,
      previewClass: 'rendered-markdown',
      previewRender: (markdown) => renderMarkdown(markdown, true)
    })

    applyToolbarIcons(this.editor)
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
