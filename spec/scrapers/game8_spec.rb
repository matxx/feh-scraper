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

  describe '#delete_outdated_pages' do
    before do
      files[detailed_path] = JSON.generate([unit('1', '9.9'), unit('2', '9.0')])
      ['1', '2'].each do |id|
        files["game8/html/units_red/#{id}.html"] = 'html'
        files["game8/json/units_red/#{id}.json"] = '{}'
      end
    end

    it 'forgets only the pages whose rating changed on the index' do
      game8.delete_outdated_pages(:units_red, [unit('1', '9.5'), unit('2', '9.0'), unit('3', '9.0')])

      expect(files.keys).to contain_exactly(
        detailed_path, 'game8/html/units_red/2.html', 'game8/json/units_red/2.json',
      )
      expect(JSON.parse(files[detailed_path])).to eq([unit('2', '9.0')])
    end

    it 'keeps everything when the index has no rating' do
      list = [unit('1', nil), unit('2', ''), { 'game8_id' => nil, 'game8_rating' => '9.0' }]

      expect { game8.delete_outdated_pages(:units_red, list) }.not_to(change(files, :dup))
    end

    it 'detects the changes of grade of the sacred seals' do
      files['game8/json/detailed/skills_s.json'] = JSON.generate([{ 'game8_id' => '4', 'game8_grade' => 'A' }])

      game8.delete_outdated_pages(:skills_s, [{ 'game8_id' => '4', 'game8_grade' => 'S' }])

      expect(JSON.parse(files['game8/json/detailed/skills_s.json'])).to eq([])
    end

    it 'does nothing without detailed file' do
      files.delete(detailed_path)

      expect { game8.delete_outdated_pages(:units_red, [unit('1', '9.5')]) }.not_to(change(files, :dup))
    end
  end

  def unit(id, rating)
    { 'game8_id' => id, 'game8_rating' => rating }
  end
end
