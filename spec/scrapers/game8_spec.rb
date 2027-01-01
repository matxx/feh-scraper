# frozen_string_literal: true

require 'scrapers/game8'

RSpec.describe Scrapers::Game8 do
  subject(:game8) { described_class.new(level: Logger::FATAL) }

  let(:files) { {} }
  let(:detailed_path) { 'game8/json/detailed/units_red.json' }

  before do
    allow_any_instance_of(described_class).to receive(:setup_s3)
    allow(game8).to receive(:file_exist?) { |path| files.key?(path) }
    allow(game8).to receive(:file_read) { |path| files.fetch(path) }
    allow(game8).to receive(:file_write) { |path, string| files[path] = string }
    allow(game8).to receive(:file_delete) { |path| files.delete(path) }
  end

  describe '#scrape_pages' do
    let(:fetched) { [] }
    let(:list) { [unit('1', '9.5'), unit('2', '9.0')] }
    let(:responses) { Hash.new('new html') }

    before do
      allow(game8).to receive(:page_ids).and_return({ units_red: 'index' })
      allow(game8).to receive(:extract_list) { list }
      allow(game8).to receive(:fetch_game8_html) do |url, **|
        id = url.split('/').last
        fetched << id unless id == 'index'
        responses[id]
      end
      files[detailed_path] = JSON.generate([unit('1', '9.9'), unit('2', '9.0')])
      ['1', '2'].each do |id|
        files["game8/html/units_red/#{id}.html"] = 'old html'
        files["game8/json/units_red/#{id}.json"] = '{}'
      end
    end

    it 'refreshes only the pages whose rating changed on the index' do
      game8.scrape_pages

      expect(fetched).to eq(['1'])
      expect(files['game8/html/units_red/1.html']).to eq('new html')
      expect(files['game8/html/units_red/2.html']).to eq('old html')
      expect(files).not_to have_key('game8/json/units_red/1.json')
      expect(files).to have_key('game8/json/units_red/2.json')
    end

    it 'exports the new rating of a refreshed page' do
      allow(game8).to receive(:extract_item) { |_kind, _html, item| item }
      game8.scrape_pages
      game8.scrape_items

      expect(JSON.parse(files[detailed_path])).to eq([unit('1', '9.5'), unit('2', '9.0')])
    end

    it 'keeps the previous data & retries at the next scrape when the new page can not be extracted' do
      allow(game8).to receive(:extract_item).and_raise('para not found')
      game8.scrape_pages
      game8.scrape_items

      expect(JSON.parse(files[detailed_path])).to eq([unit('1', '9.9'), unit('2', '9.0')])
      expect(game8.errors[:extract_item].size).to eq(1)

      game8.scrape_pages
      expect(fetched).to eq(['1', '1'])
    end

    it 'keeps the cached data when the page is not found anymore' do
      responses['1'] = nil
      game8.scrape_pages

      expect(files['game8/html/units_red/1.html']).to eq('old html')
      expect(files).to have_key('game8/json/units_red/1.json')
      expect(JSON.parse(files[detailed_path])).to eq([unit('1', '9.9'), unit('2', '9.0')])
    end

    it 'fetches nothing when the index has no rating' do
      list.replace([unit('1', nil), unit('2', '')])
      game8.scrape_pages

      expect(fetched).to be_empty
    end

    it 'fetches only the missing pages without detailed file' do
      files.delete(detailed_path)
      files.delete('game8/html/units_red/2.html')
      game8.scrape_pages

      expect(fetched).to eq(['2'])
    end
  end

  describe '#scrape_items' do
    it 'does not mix a seal & a passive skill which share the same page' do
      allow(game8).to receive(:page_ids).and_return({ skills_a: 'a', skills_s: 's' })
      passive = { 'game8_id' => '4', 'game8_grade' => 'A', 'category' => 'skills_a' }
      seal = { 'game8_id' => '4', 'game8_grade' => 'S' }
      files['game8/json/index/a.skills_a.json'] = JSON.generate([passive])
      files['game8/json/index/s.skills_s.json'] = JSON.generate([seal])
      files['game8/json/detailed/skills_a.json'] = JSON.generate([passive])
      files['game8/json/skills_a/4.json'] = JSON.generate(passive)
      files['game8/html/skills_s/4.html'] = 'html'
      game8.scrape_items

      expect(JSON.parse(files['game8/json/detailed/skills_a.json'])).to eq([passive])
      expect(JSON.parse(files['game8/json/detailed/skills_s.json'])).to eq([seal.merge('category' => 'skills_s')])
    end
  end

  # ex: "Dream Deliverer+" has no page, the index links to the one of "Dream Deliverer"
  describe 'a skill without its own page' do
    let(:base) { { 'game8_id' => '5', 'game8_name' => 'Base', 'game8_rating' => '9.5' } }
    let(:plus) { { 'game8_id' => '5', 'game8_name' => 'Base+', 'game8_rating' => '9.9' } }
    let(:detailed) { JSON.parse(files['game8/json/detailed/skills_c.json']) }

    before do
      allow(game8).to receive(:page_ids).and_return({ skills_c: 'c' })
      allow(game8).to receive(:extract_list) { [base, plus] }
      allow(game8).to receive(:fetch_game8_html).and_return('html')
      allow(game8).to receive(:extract_item) { |_kind, _html, item| item.merge('game8_grade' => 'S') }
    end

    it 'has the rating of the index, without the grade of the page' do
      game8.scrape_pages
      game8.scrape_items

      expect(detailed).to eq(
        [base.merge('game8_grade' => 'S'), plus.merge('game8_grade' => nil, 'category' => 'skills_c')],
      )
    end

    it 'does not refresh the page at each scrape' do
      2.times do
        game8.scrape_pages
        game8.scrape_items
      end

      # the index & the page, only once
      expect(game8).to have_received(:fetch_game8_html).twice
      expect(detailed.map { |item| item['game8_rating'] }).to eq(['9.5', '9.9'])
    end
  end

  describe '#rating_changed?' do
    it 'detects the changes of grade of the sacred seals' do
      expect(game8.rating_changed?({ 'game8_grade' => 'S' }, { 'game8_grade' => 'A' })).to be(true)
      expect(game8.rating_changed?({ 'game8_grade' => 'A' }, { 'game8_grade' => 'A' })).to be(false)
    end
  end

  def unit(id, rating)
    { 'game8_id' => id, 'game8_rating' => rating }
  end
end
