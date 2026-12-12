import { Marked } from 'marked'
import { MARKED_CONFIG } from './marked'
import { sanitize } from './sanitize_html'

const atSignEntity = /&(?:#0*64|#[xX]0*40|commat);/
const markdownParser = new Marked({ ...MARKED_CONFIG, gfm: true })
markdownParser.use({
  extensions: [
    {
      name: 'encodedAtSign',
      level: 'inline',
      start: (source) => source.search(atSignEntity),
      tokenizer(source) {
        const match = atSignEntity.exec(source)
        if (match?.index === 0) return { type: 'encodedAtSign', raw: match[0] }
      },
      renderer: () => '&#64;'
    }
  ],
  renderer: {
    text(token) {
      // Keep an escaped at sign distinguishable from a typed mention.
      return token.type === 'escape' && token.text === '@' ? '&#64;' : false
    }
  }
})

export function renderMarkdown(markdown: string, preview = false): string {
  const html = markdownParser.parse(markdown, { async: false, breaks: preview })
  if (!preview && !markdown.includes('@')) return sanitize(html)

  // Preserve encoded at signs when the sanitizer and browser decode entities.
  let escapedAt = '\uE000\uE001'
  while (html.includes(escapedAt)) escapedAt = `\uE000${escapedAt}`
  const template = document.createElement('template')
  template.innerHTML = sanitize(
    html.replace(new RegExp(atSignEntity, 'g'), escapedAt)
  )

  if (preview) {
    // Preserve EasyMDE's new-tab behavior for existing external links.
    for (const link of template.content.querySelectorAll(
      'a[href^="http://"], a[href^="https://"]'
    )) {
      link.setAttribute('target', '_blank')
      link.setAttribute('rel', 'noopener')
    }
  }

  linkMentions(template.content, escapedAt)
  return template.innerHTML.replaceAll(escapedAt, '@')
}

function linkMentions(content: DocumentFragment, escapedAt: string) {
  const urlOrMention = new RegExp(
    String.raw`(?:[a-zA-Z][a-zA-Z0-9+.-]*://|[mM][aA][iI][lL][tT][oO]:|[wW]{3}\.)[^\s<>]+|(?<![\p{L}\p{N}_@]|${escapedAt})@([a-zA-Z0-9_]+)`,
    'gu'
  )
  const walker = document.createTreeWalker(content, NodeFilter.SHOW_TEXT)
  for (let node = walker.nextNode(); node; ) {
    const next = walker.nextNode()
    const text = node.textContent ?? ''
    if (text.includes('@') && !node.parentElement?.closest('a, code, pre')) {
      const replacement = document.createDocumentFragment()
      let offset = 0
      for (const match of text.matchAll(urlOrMention)) {
        const username = match[1]
        if (!username) continue

        const link = document.createElement('a')
        link.href = `/users/${username}`
        link.textContent = match[0]
        link.dataset.turboFrame = '_top'
        replacement.append(text.slice(offset, match.index), link)
        offset = match.index + match[0].length
      }
      if (offset > 0) {
        replacement.append(text.slice(offset))
        node.parentNode?.replaceChild(replacement, node)
      }
    }
    node = next
  }
}
