# frozen_string_literal: true

require 'scrapers/dataset'

RSpec.describe Scrapers::Dataset::Skills do
  subject(:skills) { described_class.new(dataset) }

  let(:exports) { {} }
  let(:f_units) do
    [
      { 'TagID' => 'PID_OLD', 'ReleaseDate' => '2025-08-15', 'OnWiki' => true },
      { 'TagID' => 'PID_NEW', 'ReleaseDate' => '2027-01-01', 'OnWiki' => false },
    ]
  end
  let(:all_units) do
    [
      { id: 'PID_OLD', page: 'Old: Hero', properties: ['emblem'] },
      { id: 'PID_NEW', page: 'New: Hero', properties: ['duo'] },
    ]
  end
  let(:units) do
    instance_double(
      Scrapers::Dataset::Units, relevant_units: all_units, all_units_by_id: all_units.index_by { |x| x[:id] },
    )
  end
  let(:f_skills) do
    [
      f_skill('SID_OLD', true), f_skill('SID_NEW', false), f_skill('SID_UPDATE', false), f_skill('SID_SHARED', false),
    ]
  end
  let(:f_captains) do
    [
      { 'TagID' => '叱咤激励', 'Name' => 'Rallying Cry', 'Page' => 'Rallying Cry (Captain Skill)' },
      { 'TagID' => '多情多感', 'Name' => 'Tenderhearted', 'Page' => nil },
    ]
  end
  let(:dataset) do
    instance_double(
      Scrapers::Dataset,
      errors: Hash.new { |h, k| h[k] = [] },
      units:,
      feh_assets: instance_double(
        Scrapers::FehAssets,
        all_skills: f_skills,
        all_skills_by_tag_id: f_skills.index_by { |x| x['TagID'] },
        all_sacred_seal_costs: [],
        all_captain_skills: f_captains,
      ),
    )
  end

  def f_skill(tag, on_wiki)
    {
      'TagID' => tag, 'WikiName' => tag, 'GroupName' => tag, 'Name' => tag, 'Scategory' => 'passivea',
      'Exclusive' => '1', 'OnWiki' => on_wiki,
    }
  end

  before do
    allow(dataset).to receive(:export_files) { |files| exports.merge!(files) }
    allow(dataset.units).to receive(:asset_unit) { |unit| f_units.find { |x| x['TagID'] == unit[:id] } }

    skills.build
    old, new, update, shared = skills.all_skills
    old.merge!(game8_id: '123', owner_details: [{ 'UnitTagID' => 'PID_OLD', 'additionDate' => '2025-08-15' }])
    new[:owner_details] = [{ 'UnitTagID' => 'PID_NEW', 'additionDate' => '2027-01-01' }]
    update.merge!(owner_details: new[:owner_details], release_date: '2026-12-07')
    # its first owner is not on the wiki yet
    shared[:owner_details] = [*new[:owner_details], { 'UnitTagID' => 'PID_OLD', 'additionDate' => '2027-01-02' }]
    skills.export_skills
  end

  it 'exports what comes from the websites in skills-extras.json' do
    expect(exports['skills-extras.json'].call).to eq(
      [
        { id: 'EMBLEM_PID_OLD', release_date: '2025-08-15' },
        # the (first) owner of SID_NEW, SID_SHARED & DUO_PID_NEW is not on the wiki yet:
        # their dates are only guesses
        { id: 'SID_OLD', release_date: '2025-08-15' },
        # the date of an update is not a guess
        { id: 'SID_UPDATE', release_date: '2026-12-07' },
      ],
    )
  end

  it 'exports the links in skills-links.json, without guessing the page on the wiki' do
    expect(exports['skills-links.json'].call).to eq(
      [
        { id: 'CAPTAIN_叱咤激励', fandom_id: 'Rallying_Cry_%28Captain_Skill%29' },
        { id: 'EMBLEM_PID_OLD', fandom_id: 'Old%3A_Hero' },
        { id: 'SID_OLD', game8_id: '123', fandom_id: 'SID_OLD' },
      ],
    )
  end

  describe 'the skills without owner' do
    def release_date(attributes)
      f_skills.first.merge!(attributes)
      skills.all_skills.first.merge!(owner_details: nil, category: attributes['Scategory'])
      skills.send(:known_release_date, skills.all_skills.first)
    end

    it 'gives the date of the owned weapon to the same ones of the other colors' do
      dates = ['Keen Blárwolf+', 'Slaying Hammer', 'Atlas+'].map do |name|
        release_date('Name' => name, 'Scategory' => 'weapon')
      end

      expect(dates).to eq(['2017-12-02', '2018-09-14', '2020-03-31'])
    end

    it 'records the other skills, except the seals' do
      expect(release_date('Name' => 'Squad Ace A 1', 'Scategory' => 'sacredseal')).to be_nil
      expect(dataset.errors).not_to include(:no_owner)
      expect(release_date('Name' => 'Fury 4', 'Scategory' => 'passivea')).to be_nil
      expect(dataset.errors[:no_owner]).to eq([{ cat: 'passivea', wikiname: 'SID_OLD' }])
    end
  end
end
