# Builds a BibTeX entry from a paper's front matter and inserts it
# beneath the abstract on the paper page.

require 'cgi'

module Jekyll
  module BibtexCitation
    CONFERENCE = /
      \b(?:neurips|nips|icml|iclr|aistats|uai|chil)\b
      |conference
      |workshop
      |proceedings
    /ix

    PARTICLES = %w[van von de del di da le la der den ter ten].freeze

    module_function

    def build(page)
      override = str(fetch(page, 'bibtex'))
      return override unless override.empty?

      authors_raw = str(fetch(page, 'authors'))
      title = squash(str(fetch(page, 'title')))
      journal = squash(str(fetch(page, 'journal')))
      year_raw = str(fetch(page, 'year'))
      doi = clean_doi(str(fetch(page, 'doi')))
      url = public_url(page)
      arxiv = str(fetch(page, 'arXiv'))
      arxiv = str(fetch(page, 'arxiv')) if arxiv.empty?
      volume = str(fetch(page, 'volume'))
      number = str(fetch(page, 'issue'))
      pages = str(fetch(page, 'pages'))
      slug = str(fetch(page, 'slug'))
      year, preprint = resolve_year(year_raw, fetch(page, 'date'))

      doi = doi_from_url(url) if doi.empty?
      eprint = arxiv_id(arxiv)
      eprint = arxiv_id(url) if eprint.empty?
      url = '' if !doi.empty? && url.match?(%r{(?:doi\.org|dx\.doi\.org)/}i)

      entry_type, venue_key = classify(journal)
      authors = format_authors(authors_raw)
      key = cite_key(authors_raw, year, slug, title)

      fields = []
      fields << ['author', authors] unless authors.empty?
      fields << ['title', protect(title)] unless title.empty?
      fields << [venue_key, protect(journal)] unless journal.empty?
      fields << ['volume', latex(volume)] unless volume.empty?
      fields << ['number', latex(number)] unless number.empty?
      fields << ['pages', latex(pages)] unless pages.empty?
      fields << ['year', year] unless year.empty?
      fields << ['doi', latex(doi)] unless doi.empty?
      unless eprint.empty?
        fields << ['eprint', eprint]
        fields << ['archiveprefix', 'arXiv']
      end
      fields << ['url', latex(url)] unless url.empty?
      note = preprint_note(preprint, journal, url, eprint)
      fields << ['note', note] unless note.empty?

      render_entry(entry_type, key, fields)
    end

    def html_block(bib)
      escaped = CGI.escapeHTML(bib.to_s)
      <<~HTML
        <div class="bibtex-cite">
          <div class="bibtex-head">
            <div class="smallhead">BibTeX</div>
            <button type="button" class="bibtex-copy">Copy</button>
          </div>
          <p class="bibtex-note">Paste this entry into your .bib file.</p>
          <pre class="bibtex-entry">#{escaped}</pre>
        </div>
      HTML
    end

    # Place the citation after the abstract, including structured-abstract
    # subsections and the keyword line, and before the next section.
    def insert_after_abstract(html, snippet)
      html = html.to_s
      snippet = snippet.to_s
      heading = html.match(
        /<h([1-3])\b[^>]*\bid=["'][^"']*(?:abstract|summary)[^"']*["'][^>]*>.*?<\/h\1>/im
      )
      return html + snippet unless heading

      level = heading[1].to_i
      head_end = heading.end(0)
      tail = html[head_end..] || ''
      offset = 0

      loop do
        rest = tail[offset..] || ''
        break if rest.empty?

        if (ws = rest.match(/\A\s+/))
          offset += ws[0].length
          next
        end
        if (comment = rest.match(/\A<!--.*?-->/m))
          offset += comment[0].length
          next
        end
        if (subhead = rest.match(/\A<h([1-3])\b[^>]*>.*?<\/h\1>/im))
          break if subhead[1].to_i <= level
          offset += subhead[0].length
          next
        end
        if (block = rest.match(/\A<(p|ul|ol|div|blockquote|pre|table|figure)\b[^>]*>.*?<\/\1>/im))
          offset += block[0].length
          text = block[0].gsub(/<[^>]+>/, ' ').gsub(/\s+/, ' ').strip
          break if text.match?(/\A(?:keywords|key\s*words|mesh(?:\s+key)?\s*words)\b/i)
          next
        end
        if (img = rest.match(/\A<img\b[^>]*\/?>/i))
          offset += img[0].length
          next
        end
        break
      end

      html[0, head_end + offset] + snippet + html[(head_end + offset)..]
    end

    def fetch(page, key)
      return nil if page.nil?
      if page.respond_to?(:[])
        value = page[key]
        return value unless value.nil?
        value = page[key.to_sym] if key.respond_to?(:to_sym)
        return value unless value.nil?
      end
      page.public_send(key) if page.respond_to?(key)
    rescue StandardError
      nil
    end

    def str(value)
      return '' if value.nil?
      value.to_s.strip
    end

    def squash(text)
      text.to_s.gsub(/\s+/, ' ').strip
    end

    def latex(text)
      text = squash(text)
      text = text.tr("\u2018\u2019\u2032", "'")
      text = text.gsub("\u201C", '``').gsub("\u201D", "''")
      text = text.gsub("\u2013", '--').gsub("\u2014", '---')
      text = text.gsub("\u00A0", ' ').gsub("\u2026", '...')
      text = text.gsub('\\') { '\\textbackslash{}' }
      text = text.gsub('&', '\\&')
      text = text.gsub('%', '\\%')
      text = text.gsub('$', '\\$')
      text = text.gsub('#', '\\#')
      text = text.gsub('_', '\\_')
      text = text.gsub('{', '\\{').gsub('}', '\\}')
      text = text.gsub('~', '\\textasciitilde{}')
      text.gsub('^', '\\textasciicircum{}')
    end

    def protect(text)
      "{#{latex(text)}}"
    end

    def classify(journal)
      return ['misc', 'journal'] if journal.empty?
      return ['inproceedings', 'booktitle'] if journal.match?(CONFERENCE)
      return ['techreport', 'institution'] if journal.match?(/PCORI|technical report/i)
      return ['incollection', 'booktitle'] if journal.match?(/reference online|encyclopedia|statsref/i)
      ['article', 'journal']
    end

    def resolve_year(year_raw, date)
      return [year_raw, false] if year_raw.match?(/\A\d{4}\z/)
      [year_from_date(date), true]
    end

    def year_from_date(date)
      return date.year.to_s if date.respond_to?(:year)
      text = date.to_s
      return text[0, 4] if text.match?(/\A\d{4}/)
      ''
    end

    def preprint_note(preprint, journal, url, eprint)
      return '' unless preprint && journal.empty?
      return 'medRxiv preprint' if url.match?(/medrxiv\.org/i)
      return 'arXiv preprint' unless eprint.empty?
      'Preprint'
    end

    def public_url(page)
      candidates = [
        str(fetch(page, 'external_link')),
        str(fetch(page, 'fulltext')),
        str(fetch(page, 'pdflink')),
        str(fetch(page, 'pdf'))
      ]
      candidates.each do |candidate|
        next unless candidate.match?(/\Ahttps?:\/\//i) || candidate.match?(/\A(?:bit\.ly|doi\.org|dx\.doi\.org|arxiv\.org)\b/i)
        cleaned = clean_url(candidate)
        return cleaned unless cleaned.empty?
      end
      ''
    end

    def clean_url(url)
      url = squash(url)
      return '' if url.empty?
      url = url.sub(%r{\Ahttps://https://}i, 'https://')
      url = url.sub(%r{\Ahttp://https://}i, 'https://')
      url = url.sub(%r{\Ahttps://http://}i, 'http://')
      url = "https://#{url}" unless url.match?(%r{\Ahttps?://}i)
      url
    end

    def clean_doi(doi)
      doi = squash(doi)
      doi = doi.sub(/\Adoi:\s*/i, '')
      doi = doi.sub(%r{\Ahttps?://(?:dx\.)?doi\.org/}i, '')
      doi
    end

    def doi_from_url(url)
      return '' if url.empty?
      if url =~ %r{https?://(?:dx\.)?doi\.org/(.+)\z}i
        return clean_doi(Regexp.last_match(1))
      end
      if url =~ %r{medrxiv\.org/content/(10\.\d{4,9}/\S+)}i
        return Regexp.last_match(1).sub(/[?#].*\z/, '').sub(/v\d+\z/, '')
      end
      ''
    end

    def arxiv_id(value)
      value = value.to_s.strip
      return '' if value.empty?
      return Regexp.last_match(1) if value =~ /(\d{4}\.\d{4,5})(?:v\d+)?/
      ''
    end

    def format_authors(raw)
      others = false
      parts = raw.split(',').map { |part| squash(part) }.reject(&:empty?)
      parts = parts.map do |part|
        if part.match?(/\bet\s+al\.?\z/i)
          others = true
          part.sub(/\s+et\s+al\.?\z/i, '').strip
        else
          part
        end
      end
      names = parts.reject(&:empty?).map do |part|
        corporate?(part) ? "{{#{latex(part)}}}" : format_personal_name(part)
      end
      names << 'others' if others
      names.join(' and ')
    end

    def corporate?(name)
      name.match?(/\A(?:for|as part|on behalf|and)\b/i) ||
        name.match?(/\b(?:study group|core team|consortium|collaboration|investigators|committee|dream team)\b/i)
    end

    def name_parts(name)
      tokens = name.split(/\s+/)
      return [tokens[0].to_s, ''] if tokens.length <= 1

      # "Guinney J" is surname-then-initial, unlike "Anru R. Zhang".
      if tokens.last.match?(/\A[A-Za-z]\.?\z/)
        return [tokens[0..-2].join(' '), tokens.last]
      end

      surname = [tokens.pop]
      while tokens.any? && PARTICLES.include?(tokens.last.downcase.delete('.'))
        surname.unshift(tokens.pop)
      end
      [surname.join(' '), tokens.join(' ')]
    end

    def format_personal_name(name)
      surname, given = name_parts(name)
      return "{#{latex(surname)}}" if given.empty?
      "{#{latex(surname)}}, #{latex(given)}"
    end

    def cite_key(authors_raw, year, slug, title)
      first = authors_raw.split(',').map { |part| squash(part) }.find do |part|
        stripped = part.sub(/\s+et\s+al\.?\z/i, '').strip
        !stripped.empty? && !corporate?(stripped)
      end
      last = if first
               name = first.sub(/\s+et\s+al\.?\z/i, '').strip
               surname, = name_parts(name)
               ascii_fold(surname).downcase.gsub(/[^a-z]/, '')
             end
      last = 'paper' if last.nil? || last.empty?
      tail = ascii_fold(slug).downcase.gsub(/[^a-z0-9]/, '')
      tail = tail.sub(/\A#{last}/, '') if last != 'paper'
      tail = tail.sub(/\A#{year}/, '') unless year.empty?
      if tail.empty?
        tail = ascii_fold(title).downcase.gsub(/[^a-z0-9]/, '')[0, 32]
      end
      tail = 'paper' if tail.nil? || tail.empty?
      "#{last}#{year}#{tail}"
    end

    def ascii_fold(text)
      text.to_s.unicode_normalize(:nfkd).gsub(/\p{M}/, '')
    end

    def render_entry(type, key, fields)
      width = fields.map { |(name, _)| name.length }.max
      body = fields.map { |name, value| "  #{name.ljust(width)} = {#{value}}" }.join(",\n")
      "@#{type}{#{key},\n#{body}\n}"
    end
  end

  class PaperWithBibtex < Liquid::Block
    def render(context)
      body = super
      page = context['page']
      bib = BibtexCitation.build(page)
      BibtexCitation.insert_after_abstract(body, BibtexCitation.html_block(bib))
    end
  end

  class PaperBibtex < Liquid::Tag
    def render(context)
      BibtexCitation.html_block(BibtexCitation.build(context['page']))
    end
  end
end

Liquid::Template.register_tag('paper_with_bibtex', Jekyll::PaperWithBibtex)
Liquid::Template.register_tag('paper_bibtex', Jekyll::PaperBibtex)
