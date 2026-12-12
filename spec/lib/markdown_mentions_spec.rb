require "commonmarker"
require "nokogiri"
require_relative "../../lib/markdown_mentions"

RSpec.describe MarkdownMentions do
  it "recognizes usernames in nested prose and deduplicates case variants in order" do
    markdown = File.read(File.expand_path("../support/assets/markdown_mentions.md", __dir__))

    expect(described_class.usernames(markdown)).to eq(%w[mixed nosuchuser sam_42 spoiler _crew 42 new confirm me])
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
