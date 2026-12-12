require "commonmarker"
require "nokogiri"
require_relative "../../lib/markdown_mentions"

RSpec.describe MarkdownMentions do
  it "recognizes usernames in nested prose and deduplicates case variants in order" do
    markdown = <<~MARKDOWN
      Thanks, **@Sam** (@missing).
      > _@Sam_42_ and ||@spoiler||

      - @_crew and @42 and @sam
    MARKDOWN

    expect(described_class.usernames(markdown)).to eq(%w[sam missing sam_42 spoiler _crew 42])
  end

  it "skips code, links, image alt text, URLs, and nonliteral at signs" do
    markdown = <<~'MARKDOWN'
      a@Sam.example é@Sam @@Sam @Karl \@Sam &#64;Sam &#x40;Sam &commat;Sam
      `@Sam` and [@Sam](https://example.test/@Sam) and ![@Sam](/img)
      https://example.test/@Sam ftp://example.test/@Sam

      ```
      @Sam
      ```
    MARKDOWN

    expect(described_class.usernames(markdown)).to eq([])
  end

  it "skips raw HTML links and attributes while recognizing surrounding prose" do
    markdown = '<a href="/@Sam">**@Sam**</a> and <span title="@Sam">@Alex</span>'

    expect(described_class.usernames(markdown)).to eq(["alex"])
  end
end
