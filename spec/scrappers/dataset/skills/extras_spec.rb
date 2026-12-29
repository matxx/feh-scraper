# frozen_string_literal: true

require 'scrappers/dataset'

RSpec.describe Scrappers::Dataset::Skills do
  subject(:skills) { described_class.new(dataset) }

  let(:exports) { {} }
  let(:duo) { { 'TagID' => 'PID_NEW', 'DuoSkill' => 'Grants Atk+6.' } }
  let(:f_units) do
    [
      { 'TagID' => 'PID_OLD', 'ReleaseDate' => '2025-08-15', 'OnWiki' => true },
      { 'TagID' => 'PID_NEW', 'ReleaseDate' => '2027-01-01', 'OnWiki' => false },
    ]
  end
  let(:all_units) do
    [
      { id: 'PID_OLD', page: 'Old: Hero', version: '9.8' },
      { id: 'PID_NEW', page: 'New: Hero', version: '11.0' },
    ]
  end
  let(:f_skills) do
    [
      f_skill('SID_OLD', true), f_skill('SID_NEW', false), f_skill('SID_UPDATE', false), f_skill('SID_SHARED', false),
    ]
  end
  let(:dataset) do
    instance_double(
      Scrappers::Dataset,
      errors: Hash.new { |h, k| h[k] = [] },
      constants: Hash.new(0),
      s3: nil,
      units: instance_double(Scrappers::Dataset::Units, all_units_by_id: all_units.index_by { |x| x[:id] }),
      feh_assets: instance_double(
        Scrappers::FehAssets,
        all_skills: f_skills,
        all_skills_by_tag_id: f_skills.index_by { |x| x['TagID'] },
        all_sacred_seal_costs: [],
        all_duo_heroes: [duo],
        all_harmonized_heroes: [],
        all_emblem_heroes: [],
      ),
    )
  end

  def f_skill(tag, on_wiki)
    {
      'TagID' => tag, 'WikiName' => tag, 'GroupName' => tag, 'Name' => tag, 'Scategory' => 'passivea', 'SP' => '50',
      'Exclusive' => '1', 'CanUseMove' => 'Infantry, Armored, Cavalry, Flying', 'CanUseWeapon' => 'Red Sword',
      'OnWiki' => on_wiki,
    }
  end

  before do
    allow(dataset).to receive(:export_files) { |files| exports.merge!(files) }
    allow(dataset.units).to receive(:asset_unit) { |unit| f_units.find { |x| x['TagID'] == unit[:id] } }

    skills.build
    old, new, update, shared = skills.all_skills
    old.merge!(game8_id: '123', owner_details: [{ 'UnitTagID' => 'PID_OLD', 'additionDate' => '2025-08-15' }])
    new[:owner_details] = [{ 'UnitTagID' => 'PID_NEW', 'additionDate' => '2027-01-01' }]
    update.merge!(owner_details: new[:owner_details], release_date: '2026-12-07', version: '11.0')
    # its first owner is not on the wiki yet
    shared[:owner_details] = [*new[:owner_details], { 'UnitTagID' => 'PID_OLD', 'additionDate' => '2027-01-02' }]
    skills.export_skills
  end

  it 'exports what comes from the websites in skills-extras.json' do
    expect(exports['skills-extras.json'].call).to eq(
      [
        # the (first) owner of SID_NEW, SID_SHARED & DUO_PID_NEW is not on the wiki yet:
        # their guessed dates are only in skills.json
        { id: 'SID_OLD', release_date: '2025-08-15' },
        # the date of an update is not a guess
        { id: 'SID_UPDATE', release_date: '2026-12-07' },
      ],
    )
    expect(exports['skills.json'].call).to include(a_hash_including(id: 'SID_NEW', release_date: '2027-01-01'))
  end

  it 'exports the links in skills-links.json, without guessing the page on the wiki' do
    expect(exports['skills-links.json'].call).to eq([{ id: 'SID_OLD', game8_id: '123', fandom_id: 'SID_OLD' }])
    expect(exports['skills.json'].call.select { |x| x.key?(:fandom_id) }.pluck(:id)).to eq(['SID_OLD'])
  end
end
