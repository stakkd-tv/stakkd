module MarkdownMentions
  # Preserve whether an at sign was typed literally through Markdown and HTML decoding.
  ESCAPED_AT_SIGN = /\\\\|\\@|&(?:\#0*64|\#[xX]0*40|commat);/
  URL_OR_MENTION = %r{(?i:[a-z][a-z0-9+.-]*://|mailto:|www\.)[^\s<>]+|(?<![\p{L}\p{N}_@＠])@([a-zA-Z0-9_]+)}

  def self.usernames(markdown)
    return [] unless markdown&.include?("@")

    source = markdown.gsub(ESCAPED_AT_SIGN) { |match| (match == "\\\\") ? match : "＠" }
    html = Commonmarker.to_html(source,
      options: {render: {unsafe: true, escaped_char_spans: false}, extension: {shortcodes: false}},
      plugins: {syntax_highlighter: nil})

    # This HTML is only parsed for text. It is never sent to the browser.
    fragment = Nokogiri::HTML5.fragment(html)
    fragment.css("a, code, pre, script, style, textarea, template").remove
    fragment.xpath(".//text()").flat_map do |text|
      text.content.scan(URL_OR_MENTION).flatten.compact.map(&:downcase)
    end.uniq
  end
end
